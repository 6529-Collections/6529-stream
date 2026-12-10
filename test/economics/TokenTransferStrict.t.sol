// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

import { Test } from "forge-std/Test.sol";
import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import { TokenTransfer } from "src/economics/TokenTransfer.sol";
import {
    FeeOnTransferToken,
    MockERC20,
    NoReturnToken,
    ReturnsFalseToken
} from "../mocks/economics/EconomicsMocks.sol";

/// @dev Calls the two functions of {TokenTransfer} that no contract in `src/` calls, so that
///      their rules stay pinned: the strict `transferExact` and the strict `totalSupply` read.
contract TokenTransferStrictHarness {
    function transferExact(address asset, address to, uint256 amount) external {
        TokenTransfer.transferExact(asset, to, amount);
    }

    function totalSupply(address asset) external view returns (uint256) {
        return TokenTransfer.totalSupply(asset);
    }
}

/// @notice `TokenTransfer.transferExact` is the strict form of a transfer out: the token's
///         `transfer` must return one word holding `true`, and both balances must move by
///         exactly the amount. `RevenueEscrow.flush` uses the form that also takes an empty
///         return; these tests pin the difference between the two.
contract TokenTransferStrictTest is Test {
    uint256 private constant AMOUNT = 1_000e18;

    TokenTransferStrictHarness private harness;
    address private recipient = makeAddr("recipient");

    function setUp() public {
        harness = new TokenTransferStrictHarness();
    }

    function test_TransferExact_MovesExactlyTheAmount() public {
        MockERC20 t = new MockERC20("Plain", "PLN");
        t.mint(address(harness), AMOUNT);
        harness.transferExact(address(t), recipient, AMOUNT - 1);
        assertEq(t.balanceOf(recipient), AMOUNT - 1, "the recipient has the amount");
        assertEq(t.balanceOf(address(harness)), 1, "the sender keeps the rest");
    }

    /// @dev The strict form refuses what `transferExactAllowingNoReturn` takes: a `transfer`
    ///      that moves the exact amount and returns nothing.
    function test_TransferExact_RefusesATransferThatReturnsNothing() public {
        NoReturnToken t = new NoReturnToken();
        t.mint(address(harness), AMOUNT);
        vm.expectRevert(
            abi.encodeWithSelector(
                TokenTransfer.TokenCallFailed.selector, address(t), IERC20.transfer.selector
            )
        );
        harness.transferExact(address(t), recipient, AMOUNT);
        assertEq(t.balanceOf(address(harness)), AMOUNT, "nothing moved");
    }

    function test_TransferExact_RefusesAFalseReturn() public {
        ReturnsFalseToken t = new ReturnsFalseToken();
        t.mint(address(harness), AMOUNT);
        vm.expectRevert(
            abi.encodeWithSelector(
                TokenTransfer.TokenCallFailed.selector, address(t), IERC20.transfer.selector
            )
        );
        harness.transferExact(address(t), recipient, AMOUNT);
        assertEq(t.balanceOf(address(harness)), AMOUNT, "nothing moved");
    }

    function test_TransferExact_RefusesATransferThatIsNotExact() public {
        FeeOnTransferToken t = new FeeOnTransferToken();
        t.mint(address(harness), AMOUNT);
        vm.expectRevert(
            abi.encodeWithSelector(TokenTransfer.TokenBalanceMismatch.selector, address(t))
        );
        harness.transferExact(address(t), recipient, AMOUNT);
        assertEq(t.balanceOf(address(harness)), AMOUNT, "nothing moved");
    }

    function test_TransferExact_RefusesMoreThanTheBalance() public {
        MockERC20 t = new MockERC20("Plain", "PLN");
        t.mint(address(harness), AMOUNT);
        vm.expectRevert(
            abi.encodeWithSelector(TokenTransfer.TokenBalanceMismatch.selector, address(t))
        );
        harness.transferExact(address(t), recipient, AMOUNT + 1);
    }

    function testFuzz_TransferExact_MovesAnyAmountUpToTheBalance(uint256 amount) public {
        amount = bound(amount, 1, AMOUNT);
        MockERC20 t = new MockERC20("Plain", "PLN");
        t.mint(address(harness), AMOUNT);
        harness.transferExact(address(t), recipient, amount);
        assertEq(t.balanceOf(recipient), amount, "the recipient has the amount");
        assertEq(t.balanceOf(address(harness)), AMOUNT - amount, "the sender keeps the rest");
    }

    function testFuzz_TransferExact_RefusesAnyAmountAboveTheBalance(uint256 amount) public {
        amount = bound(amount, AMOUNT + 1, type(uint256).max);
        MockERC20 t = new MockERC20("Plain", "PLN");
        t.mint(address(harness), AMOUNT);
        vm.expectRevert(
            abi.encodeWithSelector(TokenTransfer.TokenBalanceMismatch.selector, address(t))
        );
        harness.transferExact(address(t), recipient, amount);
    }

    function test_TotalSupply_ReadsTheTokensSupply() public {
        MockERC20 t = new MockERC20("Plain", "PLN");
        t.mint(recipient, AMOUNT);
        assertEq(harness.totalSupply(address(t)), AMOUNT);
    }

    /// @dev An account without code is not a token: the strict read fails.
    function test_TotalSupply_AnAccountWithoutCodeFailsTheRead() public {
        address notAToken = makeAddr("notAToken");
        vm.expectRevert(abi.encodeWithSelector(TokenTransfer.TokenReadFailed.selector, notAToken));
        harness.totalSupply(notAToken);
    }
}
