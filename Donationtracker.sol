// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/security/Pausable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

contract DonationTracker is AccessControl, Pausable, ReentrancyGuard {
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant VERIFIER_ROLE = keccak256("VERIFIER_ROLE");

    struct Campaign {
        address payable creator;
        string title;
        string description;
        uint goal;
        uint deadline;
        uint totalDonated;
        bool withdrawn;
        bool verified;
    }

    // CampaignId mappings
    mapping(uint => Campaign) public campaigns;
    uint public campaignCount;
    //Donation Mappings
    mapping(uint256 => mapping(address => uint256)) public donations;

    event CampaignCreated(uint indexed id, address indexed creator, string title, uint256 goal, uint256 deadline);
    event CampaignVerified(uint indexed id, address indexed verifier);
    event DonationReceived(uint indexed id, address indexed donor, uint256 amount);
    event FundsWithdrawn(uint indexed id, address indexed creator, uint256 amount);

    constructor() {
        _grantRole(ADMIN_ROLE, msg.sender);
        _grantRole(VERIFIER_ROLE, msg.sender);
    }

    // ========== MODIFIER======
    modifier onlyCreator(uint256 _id){
        require(campaigns[_id].creator == msg.sender, "not campaign creator");
        _;
    }

    // =======ADMIN FUNCTIONS

    // Admin can add new verifiers
    function addVerifier(address _v) external onlyRole(ADMIN_ROLE) {
        _grantRole(VERIFIER_ROLE, _v);
    }

    function removeVerifier(address _v) external onlyRole(ADMIN_ROLE) {
        _revokeRole(VERIFIER_ROLE, _v);
    }

    function pause() external onlyRole(ADMIN_ROLE){
        _pause();
    }

    function unpause() external onlyRole(ADMIN_ROLE){
        _unpause();
    }

     

    function createCampaign(
            string memory _title,
             string memory _desc,
             uint _goal,
             uint _duration) external whenNotPaused returns (uint256) {
        require(bytes(_title).length>0, "title required");
        require(_goal>0,"The goal should be geater than zero");
        require(_duration>0,"duration should be greater than zero");

        campaignCount++;
        campaigns[campaignCount] = Campaign(payable(msg.sender), _title, _desc, _goal, block.timestamp + _duration, 0, false, false);
        emit CampaignCreated(campaignCount, msg.sender, _title, _goal, block.timestamp + _duration);
        return campaignCount;
    }

    // Only verifiers can approve campaigns
    function verifyCampaign(uint _id) external onlyRole(VERIFIER_ROLE) {
        require(!campaigns[_id].verified, "Already verified");
        campaigns[_id].verified = true;
        emit CampaignVerified(_id, msg.sender);
    }

    function donate(uint _id) external payable whenNotPaused nonReentrant {
        Campaign storage c = campaigns[_id];

        require(c.verified, "Campaign not verified");
        require(block.timestamp < c.deadline, "Expired");
        require(msg.value>0,"Donation must be greater than zero");

        c.totalDonated += msg.value;
        donations[_id][msg.sender] += msg.value;

        emit DonationReceived(_id, msg.sender, msg.value);
    }

    // Only the creator can withdraw funds after campaign end
    function withdraw(uint _id) external nonReentrant whenNotPaused onlyCreator(_id){
        Campaign storage c = campaigns[_id];
        require(block.timestamp >= c.deadline, "Campaign ongoing");
        require(c.totalDonated >= c.goal, "Goal not met");
        require(!c.withdrawn, "Already withdrawn");

        c.withdrawn = true;
        uint amount = c.totalDonated;
        c.totalDonated=0;
        c.creator.transfer(amount);

        emit FundsWithdrawn(_id, msg.sender, amount);
    }


    function getCampaign(uint256 _id)
        external 
        view 
        returns(
            address payable creator,
            string memory title,
            string memory description,
            uint goal,
            uint deadline,
            uint totalDonated,
            bool withdrawn,
            bool verified
        ){
            Campaign storage c = campaigns[_id];
            require(c.creator != address(0), "Campaign does not exist");
            return(
                c.creator,
                c.title,
                c.description,
                c.goal,
                c.deadline,
                c.totalDonated,
                c.withdrawn,
                c.verified
            );
        }

    // Prevent accidental direct sends to contract without specifying campaign.
    receive() external payable {
        revert("direct deposits not allowed");
    }
}
