// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { Test } from "forge-std/Test.sol";
import { IntegrationGasReport } from "./GasReport.t.sol";

/// @dev The integration gas report with its gates callable on made-up measurements. Its
///      constructor takes an argument, so Forge does not run it as a second copy of the
///      report's suite.
contract GasReportProbe is IntegrationGasReport {
    constructor(uint256) { }

    function sample(uint256 value, uint256 cap, uint256 mode) external view {
        Row memory r;
        if (mode == 0) {
            r.total = value;
            _gasAtMost(r, cap, "test ceiling");
        } else {
            r.growth.slots = value;
            if (mode == 1) _startGates(r, value);
            else _vrfStartGates(r, value);
        }
    }

    function budgets() external pure returns (uint256[27] memory) {
        return [
            START_BUDGET,
            VRF_START_BUDGET,
            SETTLE_CEILING,
            ROYALTY_INFO_EXECUTION,
            FIRST_START_CEILING,
            FIRST_BID_CEILING,
            STARTER_CEILING,
            BID_CEILING,
            AUTHORIZE_CEILING,
            AUCTION_VIEW_CEILING,
            MINIMUM_BID_VIEW_CEILING,
            AUCTION_CLOCK_VIEW_CEILING,
            EDITION_OPEN_CEILING,
            EDITION_OPEN_WALLETS_CEILING,
            EDITION_BID_NEW_WORD_CEILING,
            EDITION_BID_CEILING,
            EDITION_SETTLE_CEILING,
            EDITION_CLAIM_WINNER_CEILING,
            EDITION_CLAIM_REFUND_CEILING,
            RERATE_CEILING,
            CREATE_WALLET_CEILING,
            RELEASE_FIRST_CEILING,
            SIGNED_FIRST_CEILING,
            SIGNED_LATER_CEILING,
            TOKEN_URI_BUDGET,
            TX_GAS_CAP,
            uint256(1048575)
        ];
    }
}

/// @notice The gates of the integration gas report (`GasReport.t.sol`) one step below, at and one
///         step above each budget, on made-up measurements: every gas ceiling the report names and
///         the slot maximums of its start rows.
contract GasReportGatesTest is Test {
    /// Each gate of the integration gas report is inclusive: a measurement at a gas ceiling, or at
    /// the slot maximum of a start row, passes, and one more fails. CUR-22 states a strict bound
    /// of 1,048,576, so the largest figure that passes it is 1,048,575 (PROP-GAS-1, PROP-GAS-2,
    /// CUR-22).
    function test_Gates_EachCeilingAndSlotMaximumIsInclusive() public {
        GasReportProbe p =
            GasReportProbe(vm.deployCode("GasReportGates.t.sol:GasReportProbe", abi.encode(1)));
        uint256[27] memory caps = p.budgets();
        for (uint256 j; j < caps.length; j++) {
            _points(p, caps[j], 0);
        }
        _points(p, 8, 1);
        _points(p, 9, 2);
        // CUR-22 states a strict limit, unlike the inclusive limits in the report.
        for (uint256 n = 1048575; n <= 1048577; n++) {
            _check(p, n, 1048575, 0, n < 1048576);
        }
    }

    /// @dev Checks a gate with `cap - 1`, `cap` and `cap + 1`.
    function _points(GasReportProbe p, uint256 cap, uint256 mode) private view {
        for (uint256 i; i < 3; i++) {
            _check(p, cap - 1 + i, cap, mode, i != 2);
        }
    }

    /// @dev Whether the probe's gate passes `n` against `cap`. A gate that fails reverts with
    ///      forge-std's assertion error.
    function _check(GasReportProbe p, uint256 n, uint256 cap, uint256 mode, bool expected)
        private
        view
    {
        (bool ok, bytes memory data) =
            address(p).staticcall(abi.encodeCall(p.sample, (n, cap, mode)));
        assertEq(ok, expected);
        if (!ok) assertEq(bytes4(data), bytes4(keccak256("CheatcodeError(string)")));
    }
}
