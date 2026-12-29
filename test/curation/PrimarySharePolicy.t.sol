// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

import { CurationBase } from "./CurationBase.sol";
import { IPackageRegistry } from "src/interfaces/IPackageRegistry.sol";
import { MintFacts, MintTerms } from "src/interfaces/core/CoreTypes.sol";
import { ProductEconomics } from "src/interfaces/types/EconomicsTypes.sol";
import { PackageItem, MoveAuthorization } from "src/interfaces/types/PackageTypes.sol";
import { StreamHashing } from "src/interfaces/types/StreamHashing.sol";
import { PrimarySaleTerms } from "src/libraries/PrimarySaleTerms.sol";

contract PrimarySharePolicyTest is CurationBase {
    bytes32 private constant TAG = keccak256("6529STREAM_PRIMARY_TERMS_V1");

    function test_signedFullNetworkShareLeavesRoyaltyTermsUnchanged() public {
        _policyStub.set(ProductEconomics(address(0xFEE), 25_000, 6_529));
        PackageItem memory item = _item(lead, keccak256("full primary share"));
        item.sale.params = abi.encode(TAG, uint32(100_000), bytes(""));
        bytes32 root = StreamHashing.leaf(_hash(item));
        _register(root);
        _accept(root, leadKey);
        MoveAuthorization memory move = _move(leadKey, root, _hash(item), 0);
        bytes memory request = _request(root, item, new bytes32[](0), move);

        (MintFacts memory previewFacts, MintTerms memory previewTerms) =
            registry.preview(stream, request);
        assertEq(previewTerms.feeShare, 100_000);
        assertEq(previewTerms.params, item.sale.params);
        assertEq(previewFacts.royaltyReceiver, _policyStub.royaltyWallet());

        (MintFacts memory mintedFacts, MintTerms memory mintedTerms) =
            _authorize(root, item, new bytes32[](0), move);
        assertEq(mintedTerms.feeShare, 100_000);
        assertEq(mintedFacts.royaltyReceiver, previewFacts.royaltyReceiver);
    }

    function test_explicitShareBelowCuratedMinimumIsRefused() public {
        PackageItem memory item = _item(lead, keccak256("below curated minimum"));
        item.sale.params = abi.encode(TAG, uint32(24_999), bytes(""));
        bytes32 root = StreamHashing.leaf(_hash(item));
        _register(root);
        _accept(root, leadKey);
        MoveAuthorization memory move = _move(leadKey, root, _hash(item), 0);
        vm.expectRevert(PrimarySaleTerms.InvalidPrimarySaleTerms.selector);
        registry.preview(stream, _request(root, item, new bytes32[](0), move));
    }

    function test_signedPrimaryShareRequiresRecipientEvenWhenRoyaltyShareIsZero() public {
        PackageItem memory item = _item(lead, keccak256("primary fee recipient"));
        item.sale.params = abi.encode(TAG, uint32(25_000), bytes(""));
        bytes32 root = StreamHashing.leaf(_hash(item));
        _register(root);
        _accept(root, leadKey);
        MoveAuthorization memory move = _move(leadKey, root, _hash(item), 0);
        bytes memory request = _request(root, item, new bytes32[](0), move);

        _policyStub.set(ProductEconomics(address(0), 0, 6_529));
        vm.expectRevert(IPackageRegistry.InvalidWorkTerms.selector);
        registry.preview(stream, request);

        _policyStub.set(ProductEconomics(_policyStub.seller(), 0, 6_529));
        vm.expectRevert(IPackageRegistry.InvalidWorkTerms.selector);
        registry.preview(stream, request);

        address distinctRecipient = address(0xFEE);
        _policyStub.set(ProductEconomics(distinctRecipient, 0, 6_529));
        (MintFacts memory facts, MintTerms memory terms) = registry.preview(stream, request);
        assertEq(terms.feeRecipient, distinctRecipient);
        assertEq(terms.feeShare, 25_000);
        assertEq(facts.royaltyReceiver, _policyStub.seller());
    }
}
