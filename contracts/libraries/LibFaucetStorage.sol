// SPDX-License-Identifier: MIT
pragma solidity ^0.8.8;

library LibFaucetStorage {
    bytes32 constant STORAGE_POSITION = keccak256("diamond.faucet.storage");

    struct FaucetStorage {
        address token;
        uint256 dripAmount;
        mapping(address => uint256) nextRequestAt;
        uint256 waitTime;
    }

    function faucetStorage() internal pure returns (FaucetStorage storage fs) {
        bytes32 position = STORAGE_POSITION;
        assembly {
            fs.slot := position
        }
    }
}
