// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { IStatementLog, Statement } from "src/interfaces/IStatementLog.sol";
import { StatementLogFixture } from "./StatementLogFixture.sol";

/// @notice The statement log one step below, at and one step above two limits: the bytes of a
///         statement's URI, and the last relay nonce of a storage word.
contract StatementLogLimitsTest is StatementLogFixture {
    /// A statement's URI is at most `MAX_URI_BYTES` (8,192) bytes. One byte more is `InvalidUri`
    /// (DSP-2).
    function test_Append_LongestUri() public {
        for (uint256 n = 8191; n <= 8193; n++) {
            Statement memory d = _statement();
            d.uri = _ascii(n);
            vm.prank(platform);
            if (n > 8192) vm.expectRevert(IStatementLog.InvalidUri.selector);
            bytes32 h = stmtLog.appendPlatform(d);
            if (n <= 8192) assertNotEq(h, bytes32(0));
        }
    }

    /// Relay nonces are stored 256 to a word: nonce 255 is the last of the first word, and 256 and
    /// 257 share the second. Each revocation writes one slot and spends only its own nonce
    /// (DSP-9).
    function test_RevokeNonce_AWordHolds256Nonces() public {
        bytes32[3] memory slots;
        for (uint256 i; i < 3; i++) {
            vm.record();
            stmtLog.revokeNonce(255 + i);
            (, bytes32[] memory writes) = vm.accesses(address(stmtLog));
            assertEq(writes.length, 1);
            slots[i] = writes[0];
            for (uint256 j; j < 3; j++) {
                assertEq(stmtLog.nonceUsed(address(this), 255 + j), j <= i);
            }
        }
        assertNotEq(slots[0], slots[1]);
        assertEq(slots[1], slots[2]);
    }
}
