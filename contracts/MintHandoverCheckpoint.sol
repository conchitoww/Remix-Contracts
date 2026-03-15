// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC1155/ERC1155.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
// Note: If Remix gives an import error here, change "security" to "utils" based on your OpenZeppelin version
import "@openzeppelin/contracts/security/ReentrancyGuard.sol"; 
import "@openzeppelin/contracts/utils/Strings.sol";

contract DSWDReliefTracker is ERC1155, Ownable, ReentrancyGuard {
    uint256 public currentBatchId = 0;

    // Stores the Pinata IPFS link for each batch
    mapping(uint256 => string) private _uris;

    // STATE VARIABLES FOR OBJECTIVE 2 & 3

    // Create a Struct to remember BOTH the sender and the receiver
    struct Handover {
        address sender;
        address receiver;
    }

    // Mapping to store pending handovers using the Struct
    mapping(uint256 => Handover) public pendingHandovers;

    // Events for your React Dashboard to listen to
    event ReliefBatchMinted(uint256 indexed batchId, uint256 amount, string manifestURI);
    event HandoverInitiated(uint256 indexed batchId, address indexed sender, address indexed designatedReceiver);
    event HandoverAccepted(uint256 indexed batchId, address indexed receiver, string gpsCoordinates);

    // Constructor
    constructor() ERC1155("") Ownable(msg.sender) {}

    // -----------------------------------------------------------
    // OBJECTIVE 1: BATCH TOKENIZATION
    // -----------------------------------------------------------
    function createBatch(uint256 amount, string memory manifestURI) public onlyOwner returns (uint256) {
        require(amount > 0, "Amount must be greater than 0");
        require(bytes(manifestURI).length > 0, "Manifest URI cannot be empty");

        uint256 newBatchId = currentBatchId + 1;

        // Mint the ERC-1155 tokens
        _mint(msg.sender, newBatchId, amount, "");

        // FIX: In Solidity, you must check string emptiness via bytes length
        if (bytes(_uris[newBatchId]).length == 0) {
            currentBatchId = newBatchId;
            _uris[newBatchId] = manifestURI;
        }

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
        require(truckerWallet != msg.sender, "Cannot assign to self");

        // Save BOTH the person sending it and the trucker receiving it
        pendingHandovers[batchId] = Handover({
            sender: msg.sender,
            receiver: truckerWallet
        });

        emit HandoverInitiated(batchId, msg.sender, truckerWallet);
    }

    // Step 2: Trucker accepts custody, requiring a GPS coordinate string
    function acceptHandover(uint256 batchId, string memory gpsCoordinates) public nonReentrant {
        // Retrieve the saved handover details
        Handover memory handover = pendingHandovers[batchId];

        require(handover.receiver == msg.sender, "You are not authorized to receive this batch");
        require(bytes(gpsCoordinates).length > 0, "GPS coordinates cannot be empty");
        require(bytes(gpsCoordinates).length <= 100, "GPS coordinates too long");

        // Clear the pending status securely using delete
        delete pendingHandovers[batchId];

        // Transfer tokens from the EXACT sender to the trucker
        uint256 amountToTransfer = balanceOf(handover.sender, batchId);
        _safeTransferFrom(handover.sender, msg.sender, batchId, amountToTransfer, "");

        // Fulfills Objective 3: Emits the irreversible GPS checkpoint
        emit HandoverAccepted(batchId, msg.sender, gpsCoordinates);
    }
}