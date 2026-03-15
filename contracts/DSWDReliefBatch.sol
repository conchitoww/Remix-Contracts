// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC1155/ERC1155.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/Strings.sol";

contract DSWDReliefTracker is ERC1155, Ownable {
    uint256 public currentBatchId = 0;

    // Stores the Pinata IPFS link for each batch
    mapping(uint256 => string) private _uris;

    // OBJECTIVE 2: Handover tracking (Batch ID => Trucker Wallet)
    mapping(uint256 => address) public pendingHandovers;

    // Events for your React Dashboard to listen to
    event ReliefBatchMinted(uint256 indexed batchId, uint256 amount, string manifestURI);
    event HandoverInitiated(uint256 indexed batchId, address indexed sender, address indexed designatedReceiver);
    event HandoverAccepted(uint256 indexed batchId, address indexed receiver, string gpsCoordinates);

    constructor() ERC1155("") Ownable(msg.sender) {}

    // -----------------------------------------------------------
    // OBJECTIVE 1: BATCH TOKENIZATION
    // -----------------------------------------------------------
    function createBatch(uint256 amount, string memory manifestURI) public onlyOwner returns (uint256) {
        currentBatchId++;
        uint256 newBatchId = currentBatchId;

        // Mint the ERC-1155 tokens
        _mint(msg.sender, newBatchId, amount, "");
        _uris[newBatchId] = manifestURI;

        emit ReliefBatchMinted(newBatchId, amount, manifestURI);
        return newBatchId;
    }

    function uri(uint256 batchId) public view override returns (string memory) {
        return _uris[batchId];
    }

    // -----------------------------------------------------------
    // OBJECTIVE 2 & 3: HANDOVER & GPS SMART CONTRACT
    // -----------------------------------------------------------
    
    // Step 1: Warehouse Admin assigns a batch to a specific Trucker
    function initiateHandover(uint256 batchId, address truckerWallet) public {
        require(balanceOf(msg.sender, batchId) > 0, "You do not own this batch");
        require(truckerWallet != address(0), "Invalid trucker address");

        pendingHandovers[batchId] = truckerWallet;
        emit HandoverInitiated(batchId, msg.sender, truckerWallet);
    }

    // Step 2: Trucker accepts custody, requiring a GPS coordinate string
    function acceptHandover(uint256 batchId, string memory gpsCoordinates) public {
        require(pendingHandovers[batchId] == msg.sender, "You are not authorized to receive this batch");
        
        // Clear the pending status
        pendingHandovers[batchId] = address(0);

        // Transfer the actual tokens from the Warehouse to the Trucker
        _safeTransferFrom(owner(), msg.sender, batchId, balanceOf(owner(), batchId), "");

        // Fulfills Objective 3: Emits the irreversible GPS checkpoint to the public ledger
        emit HandoverAccepted(batchId, msg.sender, gpsCoordinates);
    }
}