// SPDX-License-Identifier: MIT
pragma solidity ^0.8.17;

import {LibDiamond} from "../libraries/LibDiamond.sol";
import {LibFaucetStorage} from "../libraries/LibFaucetStorage.sol";
import {IERC20} from "../interfaces/IERC20.sol";

contract FaucetFacet {
    using LibFaucetStorage for LibFaucetStorage.FaucetStorage;

    event TokensClaimed(address indexed claimer, uint256 amount);
    event DripAmountSet(uint256 oldAmount, uint256 newAmount);
    event TokensDeposited(address indexed depositor, uint256 amount);

    modifier onlyOwner() {
        LibDiamond.enforceIsContractOwner();
        _;
    }

    function initFaucet(address _token, uint256 _dripAmount, uint256 _waitTime) external onlyOwner {
        LibFaucetStorage.FaucetStorage storage fs = LibFaucetStorage.faucetStorage();
        fs.token = _token;
        fs.dripAmount = _dripAmount;
        fs.waitTime = _waitTime;
    }

    function requestTokens() external {
        LibFaucetStorage.FaucetStorage storage fs = LibFaucetStorage.faucetStorage();
        require(block.timestamp >= fs.nextRequestAt[msg.sender], "Not yet eligible");
        fs.nextRequestAt[msg.sender] = block.timestamp + fs.waitTime;

        IERC20 token = IERC20(fs.token);
        require(token.balanceOf(address(this)) >= fs.dripAmount, "Faucet empty");

        token.transfer(msg.sender, fs.dripAmount);
        emit TokensClaimed(msg.sender, fs.dripAmount);
    }

    function setDripAmount(uint256 _newDripAmount) external onlyOwner {
        LibFaucetStorage.FaucetStorage storage fs = LibFaucetStorage.faucetStorage();
        uint256 oldAmount = fs.dripAmount;
        fs.dripAmount = _newDripAmount;
        emit DripAmountSet(oldAmount, _newDripAmount);
    }

    function depositTokens(uint256 _amount) external {
        LibFaucetStorage.FaucetStorage storage fs = LibFaucetStorage.faucetStorage();
        IERC20 token = IERC20(fs.token);

        require(
            token.transferFrom(msg.sender, address(this), _amount),
            "Transfer failed"
        );

        emit TokensDeposited(msg.sender, _amount);
    }
}
