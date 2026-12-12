// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

import { IERC165 } from "@openzeppelin/contracts/utils/introspection/IERC165.sol";
import { CheckReplacement } from "script/CheckReplacement.sol";
import { DeployCore } from "script/DeployCore.sol";
import { PackageRegistry } from "src/curation/PackageRegistry.sol";
import { VrfEntropyModule } from "src/entropy/VrfEntropyModule.sol";
import { Accounts } from "src/identity/Accounts.sol";
import { IArtistRegistry, IConsolidationSource } from "src/interfaces/IArtistRegistry.sol";
import { ICurationVerifier } from "src/interfaces/ICurationVerifier.sol";
import { IEconomicsResolver } from "src/interfaces/IEconomicsResolver.sol";
import { IEntropyModule } from "src/interfaces/IEntropyModule.sol";
import { IPackageRegistry } from "src/interfaces/IPackageRegistry.sol";
import { IAccounts } from "src/interfaces/core/IAccounts.sol";
import { IModuleSlots } from "src/interfaces/core/IModules.sol";
import { SeedPolicy } from "src/interfaces/types/PackageTypes.sol";
import { StreamHashing } from "src/interfaces/types/StreamHashing.sol";
import { EnglishAuction } from "src/sales/EnglishAuction.sol";
import { AccountsSuccessorBase } from "./AccountsSuccessor.t.sol";
import { SaleFlowBase } from "./SaleFlowBase.sol";

/// @dev Forwards every read to an accounts module, but answers that `wallet` acts for
///      `accountId`: a candidate that would hand an account to an address that lost it.
contract OneWrongWallet {
    address internal immutable inner;
    uint256 internal immutable accountId;
    address internal immutable wallet;

    constructor(address inner_, uint256 accountId_, address wallet_) {
        (inner, accountId, wallet) = (inner_, accountId_, wallet_);
    }

    fallback() external {
        if (bytes4(msg.data) == IAccounts.isWallet.selector) {
            (uint256 id, address w) = abi.decode(msg.data[4:], (uint256, address));
            if (id == accountId && w == wallet) {
                assembly ("memory-safe") {
                    mstore(0, 1)
                    return(0, 0x20)
                }
            }
        }
        (bool ok, bytes memory data) = inner.staticcall(msg.data);
        assembly ("memory-safe") {
            if iszero(ok) { revert(add(data, 0x20), mload(data)) }
            return(add(data, 0x20), mload(data))
        }
    }
}

/// @notice The check the network runs before it announces a replacement accounts module or
///         mint policy (`script/CheckReplacement.sol`), on the real deployed stack: it passes
///         for a module deployed naming the one it replaces, and fails for one that starts
///         empty, for one that would let a former root act, for one that is not wired to take
///         over (another directory, another module named as replaced, a restricted function
///         nobody mapped), and for a mint policy that would take a revoked root again.
contract ReplacementCheckTest is AccountsSuccessorBase {
    address internal frozenArtist;
    address internal pendingArtist;

    function setUp() public override {
        super.setUp();
        frozenArtist = _actor("checkFrozenArtist");
        pendingArtist = _actor("checkPendingArtist");
        _publish(_one(_work(frozenArtist, collectionId)));
        _publish(_one(_work(pendingArtist, collectionId)));
    }

    function checkAccounts(address candidate, uint256[] memory ids, address[] memory wallets)
        external
        view
    {
        CheckReplacement.accounts(
            IModuleSlots(address(directory)),
            IArtistRegistry(address(accounts)),
            IArtistRegistry(candidate),
            ids,
            wallets
        );
    }

    function checkWiring(address live, address candidate) external view {
        CheckReplacement.wiring(
            IModuleSlots(address(directory)), IArtistRegistry(live), IArtistRegistry(candidate)
        );
    }

    /// @dev An `Accounts` with the genesis arguments that reads `directory_` and names
    ///      `replaced`, with no function mapped to a role.
    function _unmapped(address directory_, address replaced) internal returns (Accounts) {
        return new Accounts(
            address(manager),
            IConsolidationSource(address(consolidation)),
            address(consolidation).codehash,
            Accounts.Wiring(
                directory_,
                address(stream),
                address(editions),
                address(ledger),
                address(statements),
                address(registry),
                replaced
            ),
            DeployCore.notPayouts(deployment)
        );
    }

    function checkPolicy(address candidate, bytes32[] memory roots)
        external
        view
        returns (uint256)
    {
        return CheckReplacement.mintPolicy(
            IPackageRegistry(address(registry)), IPackageRegistry(candidate), roots
        );
    }

    /// @dev A moved account, a frozen one, one with a change pending and one untouched.
    function _accountsInEveryState()
        internal
        returns (uint256[] memory ids, address[] memory wallets)
    {
        _moveAccount();
        uint256 frozenId = uint256(uint160(frozenArtist));
        uint256 pendingId = uint256(uint160(pendingArtist));
        _asNetwork(address(accounts), abi.encodeCall(accounts.freeze, (frozenId)));
        address second = _actor("checkSecondWallet");
        _consolidate(pendingArtist, second);
        uint256 moved = artistId;
        artistId = pendingId;
        (address keepLead, address keepNew) = (lead, newRoot);
        (lead, newRoot) = (pendingArtist, second);
        _govern(network, address(accounts), _replacement());
        (lead, newRoot, artistId) = (keepLead, keepNew, moved);

        ids = new uint256[](4);
        (ids[0], ids[1], ids[2]) = (artistId, frozenId, pendingId);
        ids[3] = uint256(uint160(_actor("checkNobody")));
        _publish(_one(_work(address(uint160(ids[3])), collectionId)));
        wallets = new address[](5);
        (wallets[0], wallets[1], wallets[2]) = (lead, newRoot, second);
        (wallets[3], wallets[4]) = (collector, makeAddr("checkNeverSeen"));
    }

    function test_ReplacementCheck_PassesForAModuleNamingTheOneItReplaces() public {
        (uint256[] memory ids, address[] memory wallets) = _accountsInEveryState();
        Accounts candidate = _newSuccessor(accounts);
        this.checkAccounts(address(candidate), ids, wallets);
        this.checkWiring(address(accounts), address(candidate));
    }

    /// @dev A candidate that answers every read as the module in force, but reads another
    ///      directory: activated, it would refuse every write.
    function test_ReplacementCheck_FailsForAModuleThatReadsAnotherDirectory() public {
        (uint256[] memory ids, address[] memory wallets) = _accountsInEveryState();
        address other = makeAddr("anotherDirectory");
        address candidate = address(_unmapped(other, address(accounts)));
        bytes memory refusal =
            abi.encodeWithSelector(CheckReplacement.WrongDirectory.selector, other);
        vm.expectRevert(refusal);
        this.checkAccounts(candidate, ids, wallets);
        vm.expectRevert(refusal);
        this.checkWiring(address(accounts), candidate);
    }

    /// @dev A candidate that names a module other than the one in force: here the module in
    ///      force was itself a replacement, and the candidate names the first module.
    function test_ReplacementCheck_FailsForAModuleThatNamesAnotherModuleAsReplaced() public {
        Accounts second = _installSuccessor();
        Accounts stale = _newSuccessor(accounts);
        vm.expectRevert(
            abi.encodeWithSelector(CheckReplacement.WrongPrevious.selector, address(accounts))
        );
        this.checkWiring(address(second), address(stale));
        // The module given as in force must be the one the directory names.
        vm.expectRevert(
            abi.encodeWithSelector(
                CheckReplacement.NotInForce.selector, address(accounts), address(second)
            )
        );
        this.checkWiring(address(accounts), address(stale));
        // A candidate naming the module in force passes.
        this.checkWiring(address(second), address(_newSuccessor(second)));
    }

    /// @dev A candidate whose restricted functions nobody mapped: each belongs to the
    ///      manager's administrator, so the network could not freeze an account. Mapping
    ///      `freeze` alone moves the refusal to `unfreeze`.
    function test_ReplacementCheck_FailsForAModuleWhoseRestrictedFunctionsAreNotMapped() public {
        (uint256[] memory ids, address[] memory wallets) = _accountsInEveryState();
        address candidate = address(_unmapped(address(directory), address(accounts)));
        uint64 expected = manager.getTargetFunctionRole(address(accounts), Accounts.freeze.selector);
        assertNotEq(expected, manager.ADMIN_ROLE(), "the network's role, not the administrator");
        bytes memory refusal = abi.encodeWithSelector(
            CheckReplacement.RoleDiffers.selector,
            Accounts.freeze.selector,
            manager.ADMIN_ROLE(),
            expected
        );
        vm.expectRevert(refusal);
        this.checkAccounts(candidate, ids, wallets);

        bytes4[] memory one = new bytes4[](1);
        one[0] = Accounts.freeze.selector;
        _asNetwork(
            address(manager),
            abi.encodeCall(manager.setTargetFunctionRole, (candidate, one, expected))
        );
        refusal = abi.encodeWithSelector(
            CheckReplacement.RoleDiffers.selector,
            Accounts.unfreeze.selector,
            manager.ADMIN_ROLE(),
            manager.getTargetFunctionRole(address(accounts), Accounts.unfreeze.selector)
        );
        vm.expectRevert(refusal);
        this.checkWiring(address(accounts), candidate);
    }

    function test_ReplacementCheck_FailsForAModuleThatStartsEmpty() public {
        (uint256[] memory ids, address[] memory wallets) = _accountsInEveryState();
        Accounts empty = new Accounts(
            address(manager),
            IConsolidationSource(address(consolidation)),
            address(consolidation).codehash,
            Accounts.Wiring(
                address(directory),
                address(stream),
                address(editions),
                address(ledger),
                address(statements),
                address(registry),
                address(0)
            ),
            DeployCore.notPayouts(deployment)
        );
        vm.expectRevert(
            abi.encodeWithSelector(
                CheckReplacement.AccountDiffers.selector, "authorityOf", artistId
            )
        );
        this.checkAccounts(address(empty), ids, wallets);
        // With no account to compare, the addresses alone show it: the first address of the
        // moved account would be its own account again.
        vm.expectRevert(
            abi.encodeWithSelector(CheckReplacement.AddressDiffers.selector, "artistIdOf", lead)
        );
        this.checkAccounts(address(empty), new uint256[](0), wallets);
    }

    function test_ReplacementCheck_FailsForAModuleThatLetsAFormerRootAct() public {
        (uint256[] memory ids, address[] memory wallets) = _accountsInEveryState();
        address wrong = address(new OneWrongWallet(address(accounts), artistId, lead));
        vm.expectRevert(
            abi.encodeWithSelector(CheckReplacement.WalletDiffers.selector, artistId, lead)
        );
        this.checkAccounts(wrong, ids, wallets);
    }

    function test_ReplacementCheck_AMintPolicyMustRefuseEveryRevokedRoot() public {
        bytes32[] memory roots = new bytes32[](4);
        for (uint256 i; i < 4; ++i) {
            roots[i] = _rootOf(_one(_work(lead, collectionId)));
        }
        // Revoked after registration, revoked in advance, registered and never revoked, and
        // never seen.
        _approve(roots[0]);
        _approve(roots[2]);
        for (uint256 i; i < 2; ++i) {
            _asNetwork(
                address(registry),
                abi.encodeCall(PackageRegistry.revokePackage, (roots[i], keccak256("revoked")))
            );
        }
        assertEq(this.checkPolicy(address(_policy(address(registry))), roots), 2);
        assertEq(this.checkPolicy(address(registry), roots), 2);

        address fresh = address(_policy(address(0)));
        vm.expectRevert(abi.encodeWithSelector(CheckReplacement.RootNotRevoked.selector, roots[0]));
        this.checkPolicy(fresh, roots);
    }

    function _policy(address replaced) internal returns (PackageRegistry) {
        return new PackageRegistry(
            address(manager),
            ICurationVerifier(address(verifier)),
            address(verifier).codehash,
            address(directory),
            IEconomicsResolver(address(economics)),
            address(0),
            cc0TextFileId,
            replaced
        );
    }
}

/// @dev An entropy module by its interface ID alone: it names no package registry.
contract EntropyNamingNoRegistry {
    function supportsInterface(bytes4 id) external pure returns (bool) {
        return id == type(IEntropyModule).interfaceId || id == type(IERC165).interfaceId;
    }
}

/// @notice The mint-policy check on a deployment with the entropy module
///         (`CheckReplacement.entropyModule`). `VrfEntropyModule` gates curated seed requests
///         on the package registry it was deployed with, so a candidate policy passes only
///         when the entropy module it names was deployed for it.
contract ReplacementCheckEntropyTest is SaleFlowBase {
    address internal artist;

    function _withVrf() internal pure override returns (bool) {
        return true;
    }

    function setUp() public override {
        super.setUp();
        artist = _actor("entropyCheckArtist");
    }

    function checkPolicy(address candidate) external view returns (uint256) {
        return CheckReplacement.mintPolicy(
            IPackageRegistry(address(registry)), IPackageRegistry(candidate), new bytes32[](0)
        );
    }

    function checkEntropy(address live, address candidate) external view returns (address) {
        return CheckReplacement.entropyModule(IPackageRegistry(live), IPackageRegistry(candidate));
    }

    /// @dev ENT-23: a candidate deployed with the genesis arguments names no entropy module.
    ///      Under it no work that takes a VRF seed starts, so the check refuses it while the
    ///      policy in force names one.
    function test_ReplacementCheck_AMintPolicyMustNameAnEntropyModule() public {
        PackageRegistry candidate = _candidate();
        vm.expectRevert(
            abi.encodeWithSelector(CheckReplacement.EntropyModuleMissing.selector, address(entropy))
        );
        this.checkPolicy(address(candidate));
        // Two policies that name none have nothing to compare.
        assertEq(this.checkEntropy(address(candidate), address(_candidate())), address(0));
    }

    /// @dev ENT-23: the module in force asks the policy in force, so a candidate that names it
    ///      is refused. So is one whose module names no registry. A module deployed for the
    ///      candidate passes.
    function test_ReplacementCheck_AMintPolicysEntropyModuleMustAskThatPolicy() public {
        PackageRegistry candidate = _candidate();
        _name(candidate, address(entropy));
        vm.expectRevert(
            abi.encodeWithSelector(
                CheckReplacement.EntropyModuleAsksAnotherPolicy.selector,
                address(entropy),
                address(registry)
            )
        );
        this.checkPolicy(address(candidate));

        address silent = address(new EntropyNamingNoRegistry());
        _name(candidate, silent);
        vm.expectRevert(
            abi.encodeWithSelector(
                CheckReplacement.EntropyModuleAsksAnotherPolicy.selector, silent, address(0)
            )
        );
        this.checkPolicy(address(candidate));

        VrfEntropyModule next = _entropyFor(candidate);
        _name(candidate, address(next));
        assertEq(this.checkPolicy(address(candidate)), 0, "no root on the list");
        assertEq(this.checkEntropy(address(registry), address(candidate)), address(next));
        // The policy in force, compared with itself, passes.
        assertEq(this.checkEntropy(address(registry), address(registry)), address(entropy));
    }

    /// @dev ENT-23, what the check guards against. The module in force refuses a root approved
    ///      only in the new policy and still requests for a root revoked only there. The module
    ///      deployed for the new policy answers the other way.
    function test_ReplacementCheck_AnEntropyModuleAsksOnlyThePolicyItWasDeployedWith() public {
        PackageRegistry candidate = _candidate();
        VrfEntropyModule next = _entropyFor(candidate);
        _name(candidate, address(next));

        Work[] memory fresh = _vrfWork();
        bytes32 freshRoot = _rootOf(fresh);
        candidate.registerPackage(freshRoot, _evidence(freshRoot), _attestation(freshRoot));
        bytes32[] memory proof = _proofOf(fresh, 0);
        vm.expectRevert(
            abi.encodeWithSelector(
                IEntropyModule.NotRequestable.selector, StreamHashing.itemHash(fresh[0].item)
            )
        );
        entropy.requestSeed(fresh[0].item, freshRoot, proof);
        assertGt(next.requestSeed(fresh[0].item, freshRoot, proof), 0, "the new module requests");

        Work[] memory carried = _vrfWork();
        bytes32 carriedRoot = _rootOf(carried);
        bytes memory attestation = _attestation(carriedRoot);
        registry.registerPackage(carriedRoot, _evidence(carriedRoot), attestation);
        candidate.registerPackage(carriedRoot, _evidence(carriedRoot), attestation);
        _asNetwork(
            address(candidate),
            abi.encodeCall(PackageRegistry.revokePackage, (carriedRoot, keccak256("revoked")))
        );
        proof = _proofOf(carried, 0);
        vm.expectRevert(
            abi.encodeWithSelector(
                IEntropyModule.NotRequestable.selector, StreamHashing.itemHash(carried[0].item)
            )
        );
        next.requestSeed(carried[0].item, carriedRoot, proof);
        assertGt(
            entropy.requestSeed(carried[0].item, carriedRoot, proof), 0, "the old module requests"
        );
    }

    /// @dev ENT-23, the replacement the check passes: a new policy with the entropy module
    ///      deployed for it. The new module takes the request of a root approved in the new
    ///      policy, and the work starts under that policy with the seed the module delivered.
    function test_ReplacementCheck_AVrfWorkStartsUnderANewPolicyAndItsEntropyModule() public {
        PackageRegistry candidate = _candidate();
        VrfEntropyModule next = _entropyFor(candidate);
        _name(candidate, address(next));
        assertEq(this.checkPolicy(address(candidate)), 0, "the check passes");
        _asNetwork(
            address(accounts),
            abi.encodeCall(
                Accounts.setPackageRegistry, (accounts.packageRegistry(), address(candidate))
            )
        );
        _asNetwork(
            address(auction),
            abi.encodeCall(
                EnglishAuction.setStreamPolicy, (auction.streamPolicy(), address(candidate))
            )
        );
        registry = candidate;

        Work[] memory works = _vrfWork();
        bytes32 root = _publish(works);
        uint256 requestId = next.requestSeed(works[0].item, root, _proofOf(works, 0));
        bytes32 word = keccak256("a word delivered to the new module");
        coordinator.fulfill(requestId, uint256(word));
        (, uint256 tokenId) = _start(root, works, 0);
        assertEq(stream.workOf(tokenId).seed, word, "the new module's seed is in the work");
        assertFalse(
            entropy.isDeliveredContent(works[0].item.contentHash), "the old module drew nothing"
        );
    }

    /// @dev A policy that names the one in force as replaced and no entropy module, as the
    ///      genesis arguments deploy it.
    function _candidate() internal returns (PackageRegistry next) {
        next = new PackageRegistry(
            address(manager),
            ICurationVerifier(address(verifier)),
            address(verifier).codehash,
            address(directory),
            IEconomicsResolver(address(economics)),
            address(0),
            cc0TextFileId,
            address(registry)
        );
        _asNetwork(address(next), abi.encodeCall(PackageRegistry.bindStream, (address(stream))));
    }

    /// @dev An entropy module with the arguments of the one in force, deployed for `policy`.
    function _entropyFor(PackageRegistry policy) internal returns (VrfEntropyModule) {
        return new VrfEntropyModule(
            address(manager),
            address(coordinator),
            address(coordinator).codehash,
            entropy.config(),
            entropy.retryDelay(),
            IPackageRegistry(address(policy)),
            address(policy).codehash,
            IModuleSlots(address(directory))
        );
    }

    function _name(PackageRegistry policy, address module) internal {
        _asNetwork(
            address(policy),
            abi.encodeCall(PackageRegistry.setEntropyModule, (policy.entropyModule(), module))
        );
    }

    function _vrfWork() internal returns (Work[] memory works) {
        Work memory w = _work(artist, collectionId);
        w.item.seedPolicy = uint8(SeedPolicy.VRF);
        works = _one(w);
    }

    function _attestation(bytes32 root) internal view returns (bytes memory) {
        return abi.encode(
            signer1,
            _sign(
                signer1,
                verifier.approvalDigest(root, _evidence(root), verifier.signerEpoch(signer1))
            )
        );
    }
}
