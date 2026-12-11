// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

import { Test } from "forge-std/Test.sol";
import { AccessManager } from "@openzeppelin/contracts/access/manager/AccessManager.sol";
import { RevenueEscrow } from "src/economics/RevenueEscrow.sol";
import { SplitLedger } from "src/economics/SplitLedger.sol";
import { IRevenueEscrow } from "src/economics/interfaces/IRevenueEscrow.sol";
import { SymResolver, SymSink } from "./LedgerSymbolic.t.sol";

/// @dev Start a step with a single ETH credit. Only the fixture writes storage directly.
contract CreditHarness is RevenueEscrow {
    constructor(address manager, SplitLedger ledger) RevenueEscrow(manager, ledger) { }

    function seed(address wallet, Credit memory c) external {
        credits[wallet][address(0)] = c;
        totalOwed[address(0)] = c.aged + c.maturing + c.recent;
    }
}

/// @notice ECO-45 and INV-ECO-6. A deposit or expiry from any ordered credit with no other debt.
///         The previous period need not equal the current one. The clock, the period and
///         all three balances span their storage widths. The network starts with no credit.
contract CreditSymbolicTest is Test {
    address internal constant WALLET = address(0xA001);
    address internal network;
    CreditHarness internal escrow;
    SymResolver internal resolver;

    function setUp() public {
        resolver = new SymResolver();
        network = address(new SymSink());
        escrow = new CreditHarness(
            address(new AccessManager(address(this))), new SplitLedger(resolver, network)
        );
    }

    function _start(RevenueEscrow.Credit memory c, uint48 nowAt, uint48 period)
        internal
        returns (uint256 total, uint256 due)
    {
        vm.assume(c.maturingLastAt <= c.lastAt);
        vm.assume(c.recent == 0 || c.maturingLastAt <= c.openedAt);
        vm.assume(c.openedAt <= c.lastAt);
        vm.assume(c.lastAt <= nowAt);
        vm.assume(c.aged <= type(uint256).max - c.maturing);
        vm.assume(c.aged + c.maturing <= type(uint256).max - c.recent);
        total = c.aged + c.maturing + c.recent;
        vm.warp(nowAt);
        resolver.setUnclaimedPeriod(period);
        escrow.seed(WALLET, c);
        vm.deal(address(escrow), total);

        due = c.aged;
        if (nowAt - c.maturingLastAt >= period) due += c.maturing;
        if (nowAt - c.lastAt >= period) due += c.recent;
    }

    /// @dev The last deposit in each group decides when it matures. A period increase
    ///      cannot make a balance already recorded as aged young again.
    function check_ExpiryFromAnyCredit(RevenueEscrow.Credit memory c, uint48 nowAt, uint48 period)
        public
    {
        (uint256 total, uint256 due) = _start(c, nowAt, period);
        assert(escrow.expirableAt(WALLET, address(0), nowAt) == due);
        (bool ok, bytes memory data) =
            address(escrow).call(abi.encodeCall(escrow.expire, (WALLET, address(0))));
        assert(ok == (due != 0));
        if (ok) {
            assert(data.length == 32 && abi.decode(data, (uint256)) == due);
        } else if (total == 0) {
            assert(data.length == 68 && bytes4(data) == IRevenueEscrow.NothingOwed.selector);
        } else {
            assert(data.length == 100 && bytes4(data) == IRevenueEscrow.CreditNotExpired.selector);
        }
        assert(escrow.owed(WALLET, address(0)) == total - due);
        assert(escrow.owed(network, address(0)) == due);
        assert(escrow.totalOwed(address(0)) == total);
        assert(address(escrow).balance == total);
        assert(escrow.expirableAt(WALLET, address(0), nowAt) == 0);
        assert(escrow.expirableAt(network, address(0), nowAt) == 0);
    }

    /// @dev A deposit that fits adds exactly its amount, leaves every due unit aged
    ///      and preserves the ordering of the next step's timestamps.
    function check_DepositFromAnyCredit(
        RevenueEscrow.Credit memory c,
        uint48 nowAt,
        uint48 period,
        uint256 amount
    ) public {
        (uint256 total, uint256 due) = _start(c, nowAt, period);
        vm.assume(amount > 0 && amount <= type(uint256).max - total);
        vm.deal(address(this), amount);
        (bool ok,) =
            address(escrow).call{ value: amount }(abi.encodeCall(escrow.depositETH, (WALLET)));
        assert(ok);
        (
            uint256 aged,
            uint256 maturing,
            uint256 recent,
            uint48 previous,
            uint48 opened,
            uint48 last
        ) = escrow.credits(WALLET, address(0));
        assert(aged == due && recent >= amount);
        assert(previous <= opened && opened <= last && last == nowAt);
        assert(aged + maturing + recent == total + amount);
        assert(escrow.totalOwed(address(0)) == total + amount);
        assert(address(escrow).balance == total + amount);
    }

    /// @notice Exercise the deposit at both zero wait and the largest possible wait.
    function test_DepositAtBothPeriods() public {
        check_DepositFromAnyCredit(RevenueEscrow.Credit(1, 2, 3, 5, 6, 7), 10, 0, 4);
        check_DepositFromAnyCredit(RevenueEscrow.Credit(1, 2, 3, 5, 6, 7), 10, type(uint48).max, 4);
    }

    /// @notice An empty credit and a young credit give different reasons to wait.
    function test_ExpiryRefusals() public {
        check_ExpiryFromAnyCredit(RevenueEscrow.Credit(0, 0, 0, 0, 0, 0), 10, 5);
        check_ExpiryFromAnyCredit(RevenueEscrow.Credit(0, 0, 1, 0, 7, 7), 10, 5);
    }

    /// @notice The previous window is due at this second and the open one is still young.
    function test_MixedCreditAtTheDeadline() public {
        check_ExpiryFromAnyCredit(RevenueEscrow.Credit(1, 2, 3, 5, 6, 7), 10, 5);
    }
}
