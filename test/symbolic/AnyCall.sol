// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

/// @dev The cheat codes of Halmos itself, declared here so that the tests add no library.
interface Svm {
    /// @dev Every slot of `account` that nothing has written yet holds any value from now on.
    function enableSymbolicStorage(address account) external;

    /// @dev Calldata for any state-changing function of the named contract, with any arguments.
    function createCalldata(string memory contractName) external returns (bytes memory);

    /// @dev Any value of `bits` bits. A counterexample shows it under `name`.
    function createUint(uint256 bits, string memory name) external returns (uint256);
}

/// @dev An access manager that gives one answer to every question. The check chooses the answer,
///      so a proof covers every answer a manager can give to the one call it is asked about. A
///      manager that reverts is the answer "no": `AccessManaged` reads a failed question that way.
contract AnyAuthority {
    bool internal immediate;
    uint32 internal delay;
    bool internal consumes;

    function set(bool immediate_, uint32 delay_, bool consumes_) external {
        immediate = immediate_;
        delay = delay_;
        consumes = consumes_;
    }

    function canCall(address, address, bytes4) external view returns (bool, uint32) {
        return (immediate, delay);
    }

    function consumeScheduledOp(address, bytes calldata) external view {
        require(consumes, "not scheduled");
    }
}
