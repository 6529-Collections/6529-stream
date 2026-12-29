// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

import { IndependentStreamFixture } from "./IndependentStreamFixture.sol";
import { MintFacts, MintTerms } from "src/interfaces/core/CoreTypes.sol";
import { MediaFile } from "src/interfaces/types/ContentTypes.sol";
import { PackageItem } from "src/interfaces/types/PackageTypes.sol";
import { IIndependentStreamRegistry } from "src/interfaces/IIndependentStreamRegistry.sol";
import { StreamHashing } from "src/interfaces/types/StreamHashing.sol";
import { PrimarySaleTerms } from "src/libraries/PrimarySaleTerms.sol";
import { SignatureVerifier } from "src/libraries/SignatureVerifier.sol";

contract IndependentPrimarySharePolicyTest is IndependentStreamFixture {
    bytes32 private constant TAG = keccak256("6529STREAM_PRIMARY_TERMS_V1");

    function test_signedFullNetworkShareKeepsContractRoyaltyShare() public {
        (PackageItem memory item, MediaFile[] memory media) = _item(501);
        item.sale.params = abi.encode(TAG, uint32(100_000), bytes(""));
        _approve(address(fStream), item, RATE);
        bytes memory request = _request(item, media, new bytes[](0));

        (MintFacts memory previewFacts, MintTerms memory previewTerms) =
            registry.preview(address(fStream), request);
        assertEq(previewTerms.feeShare, 100_000);
        assertEq(previewTerms.params, item.sale.params);

        (, MintFacts memory mintedFacts, MintTerms memory mintedTerms) =
            indSale.start(address(registry), address(fStream), request);
        assertEq(mintedTerms.feeShare, 100_000);
        assertEq(mintedFacts.royaltyReceiver, previewFacts.royaltyReceiver);
        assertEq(registry.feeShareOf(address(fStream)), SHARE);
    }

    function test_explicitShareBelowIndependentMinimumIsRefused() public {
        (PackageItem memory item, MediaFile[] memory media) = _item(502);
        item.sale.params = abi.encode(TAG, uint32(9_999), bytes(""));
        _approve(address(fStream), item, RATE);
        vm.expectRevert(PrimarySaleTerms.InvalidPrimarySaleTerms.selector);
        registry.preview(address(fStream), _request(item, media, new bytes[](0)));
    }

    function test_alteringSignedShareNeedsFreshApprovalAndConsent() public {
        address[] memory collaborators = new address[](1);
        collaborators[0] = collab;
        (PackageItem memory item, MediaFile[] memory media) = _itemOf(503, 0, collaborators);
        item.sale.params = abi.encode(TAG, uint32(40_000), bytes(""));
        _approve(address(fStream), item, RATE);
        bytes[] memory consents = new bytes[](1);
        consents[0] = _consent(collabKey, address(fStream), item, RATE);
        registry.preview(address(fStream), _request(item, media, consents));

        item.sale.params = abi.encode(TAG, uint32(100_000), bytes(""));
        vm.expectRevert(
            abi.encodeWithSelector(
                IIndependentStreamRegistry.ItemNotApproved.selector,
                address(fStream),
                StreamHashing.itemHash(item)
            )
        );
        registry.preview(address(fStream), _request(item, media, consents));
        assertFalse(registry.itemOf(address(fStream), StreamHashing.itemHash(item)).approved);

        _approve(address(fStream), item, RATE);
        vm.expectRevert(abi.encodeWithSelector(SignatureVerifier.InvalidSignature.selector, collab));
        registry.preview(address(fStream), _request(item, media, consents));
    }
}
