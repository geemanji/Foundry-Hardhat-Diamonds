// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.17;

import "forge-std/Test.sol";
import "../contracts/Diamond.sol";
import "../contracts/interfaces/IDiamondCut.sol";
import "../contracts/interfaces/IERC20.sol";
import "../contracts/facets/DiamondCutFacet.sol";
import "../contracts/facets/DiamondLoupeFacet.sol";
import "../contracts/facets/OwnershipFacet.sol";
import "../contracts/facets/FaucetFacet.sol";

contract MockERC20 is IERC20 {
    string public name = "Mock Token";
    string public symbol = "MTK";
    uint8 public decimals = 18;
    
    uint256 public override totalSupply;
    mapping(address => uint256) public override balanceOf;
    mapping(address => mapping(address => uint256)) public override allowance;
    
    function mint(address to, uint256 amount) external {
        balanceOf[to] += amount;
        totalSupply += amount;
        emit Transfer(address(0), to, amount);
    }
    
    function transfer(address to, uint256 amount) external override returns (bool) {
        require(balanceOf[msg.sender] >= amount, "Insufficient");
        balanceOf[msg.sender] -= amount;
        balanceOf[to] += amount;
        emit Transfer(msg.sender, to, amount);
        return true;
    }
    
    function approve(address spender, uint256 amount) external override returns (bool) {
        allowance[msg.sender][spender] = amount;
        emit Approval(msg.sender, spender, amount);
        return true;
    }
    
    function transferFrom(address from, address to, uint256 amount) external override returns (bool) {
        require(balanceOf[from] >= amount, "Insufficient");
        require(allowance[from][msg.sender] >= amount, "Not approved");
        allowance[from][msg.sender] -= amount;
        balanceOf[from] -= amount;
        balanceOf[to] += amount;
        emit Transfer(from, to, amount);
        return true;
    }
}

contract DiamondFaucetTest is Test, IDiamondCut {
    Diamond public diamond;
    DiamondCutFacet public dCutFacet;
    DiamondLoupeFacet public dLoupe;
    OwnershipFacet public ownerF;
    FaucetFacet public faucet;
    MockERC20 public token;
    
    address public owner = address(0xABCD);
    address public user = address(0xBEEF);
    
    function setUp() public {
        vm.startPrank(owner);
        dCutFacet = new DiamondCutFacet();
        diamond = new Diamond(owner, address(dCutFacet));
        dLoupe = new DiamondLoupeFacet();
        ownerF = new OwnershipFacet();
        faucet = new FaucetFacet();
        IDiamondCut.FacetCut[] memory cut = new IDiamondCut.FacetCut[](3);
        cut[0] = IDiamondCut.FacetCut({
            facetAddress: address(dLoupe),
            action: IDiamondCut.FacetCutAction.Add,
            functionSelectors: generateSelectors("DiamondLoupeFacet")
        });
        cut[1] = IDiamondCut.FacetCut({
            facetAddress: address(ownerF),
            action: IDiamondCut.FacetCutAction.Add,
            functionSelectors: generateSelectors("OwnershipFacet")
        });
        cut[2] = IDiamondCut.FacetCut({
            facetAddress: address(faucet),
            action: IDiamondCut.FacetCutAction.Add,
            functionSelectors: generateSelectors("FaucetFacet")
        });
        IDiamondCut(address(diamond)).diamondCut(cut, address(0), "");
        token = new MockERC20();
        token.mint(owner, 1000 ether);
        token.approve(address(diamond), 1000 ether);
        FaucetFacet(address(diamond)).initFaucet(address(token), 100 ether, 60);
        vm.stopPrank();
    }
    
    function generateSelectors(string memory facetName) internal returns (bytes4[] memory selectors) {
        string[] memory cmd = new string[](3);
        cmd[0] = "node";
        cmd[1] = "scripts/genSelectors.js";
        cmd[2] = facetName;
        bytes memory res = vm.ffi(cmd);
        selectors = abi.decode(res, (bytes4[]));
    }
    
    function testReinitFails() public {
        vm.prank(user);
        vm.expectRevert();
        FaucetFacet(address(diamond)).initFaucet(address(token), 10 ether, 10);
    }
    
    function testDepositTokens() public {
        vm.startPrank(owner);
        FaucetFacet(address(diamond)).depositTokens(500 ether);
        vm.stopPrank();
        assertEq(token.balanceOf(address(diamond)), 500 ether);
    }
    
    function testRequestTokens() public {
        vm.startPrank(owner);
        token.mint(owner, 200 ether);
        token.approve(address(diamond), 200 ether);
        FaucetFacet(address(diamond)).depositTokens(200 ether);
        vm.stopPrank();
        vm.startPrank(user);
        FaucetFacet(address(diamond)).requestTokens();
        vm.stopPrank();
        assertEq(token.balanceOf(user), 100 ether);
        vm.startPrank(user);
        vm.expectRevert();
        FaucetFacet(address(diamond)).requestTokens();
        vm.stopPrank();
        vm.warp(block.timestamp + 61);
        vm.startPrank(user);
        FaucetFacet(address(diamond)).requestTokens();
        vm.stopPrank();
        assertEq(token.balanceOf(user), 200 ether);
    }
    
    function testSetDripAmount() public {
        vm.startPrank(owner);
        FaucetFacet(address(diamond)).setDripAmount(50 ether);
        vm.stopPrank();
        vm.startPrank(owner);
        token.mint(owner, 100 ether);
        token.approve(address(diamond), 100 ether);
        FaucetFacet(address(diamond)).depositTokens(100 ether);
        vm.stopPrank();
        vm.startPrank(user);
        FaucetFacet(address(diamond)).requestTokens();
        vm.stopPrank();
        assertEq(token.balanceOf(user), 50 ether);
    }
    
    function diamondCut(IDiamondCut.FacetCut[] calldata, address, bytes calldata) external override {}
}
