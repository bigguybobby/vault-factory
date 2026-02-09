// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title VaultFactory — Deploy configurable token vaults
interface IERC20 {
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function transfer(address to, uint256 amount) external returns (bool);
    function balanceOf(address) external view returns (uint256);
}

contract Vault {
    IERC20 public immutable asset;
    address public owner;
    string public name;
    uint256 public totalDeposits;
    uint256 public depositCap;
    bool public paused;

    mapping(address => uint256) public balanceOf;

    event Deposit(address indexed user, uint256 amount);
    event Withdraw(address indexed user, uint256 amount);

    modifier onlyOwner() { require(msg.sender == owner, "not owner"); _; }
    modifier whenNotPaused() { require(!paused, "paused"); _; }

    constructor(address _asset, string memory _name, uint256 _cap, address _owner) {
        asset = IERC20(_asset);
        name = _name;
        depositCap = _cap;
        owner = _owner;
    }

    function deposit(uint256 _amount) external whenNotPaused {
        require(_amount > 0, "zero amount");
        require(totalDeposits + _amount <= depositCap, "cap exceeded");
        require(asset.transferFrom(msg.sender, address(this), _amount), "transfer failed");
        balanceOf[msg.sender] += _amount;
        totalDeposits += _amount;
        emit Deposit(msg.sender, _amount);
    }

    function withdraw(uint256 _amount) external {
        require(_amount > 0, "zero amount");
        require(balanceOf[msg.sender] >= _amount, "insufficient");
        balanceOf[msg.sender] -= _amount;
        totalDeposits -= _amount;
        require(asset.transfer(msg.sender, _amount), "transfer failed");
        emit Withdraw(msg.sender, _amount);
    }

    function setPaused(bool _p) external onlyOwner { paused = _p; }
    function setCap(uint256 _cap) external onlyOwner { depositCap = _cap; }
}

contract VaultFactory {
    address public owner;
    uint256 public vaultCount;
    mapping(uint256 => address) public vaults;
    mapping(address => address[]) public vaultsByCreator;

    event VaultCreated(uint256 indexed id, address indexed vault, address indexed creator, address asset);

    modifier onlyOwner() { require(msg.sender == owner, "not owner"); _; }

    constructor() { owner = msg.sender; }

    function createVault(address _asset, string calldata _name, uint256 _cap) external returns (address) {
        require(_asset != address(0), "zero asset");
        require(bytes(_name).length > 0, "empty name");
        require(_cap > 0, "zero cap");

        Vault v = new Vault(_asset, _name, _cap, msg.sender);
        uint256 id = vaultCount++;
        vaults[id] = address(v);
        vaultsByCreator[msg.sender].push(address(v));
        emit VaultCreated(id, address(v), msg.sender, _asset);
        return address(v);
    }

    function getVaultsByCreator(address _creator) external view returns (address[] memory) {
        return vaultsByCreator[_creator];
    }
}
