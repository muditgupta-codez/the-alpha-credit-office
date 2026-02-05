// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title AlphaBank
 * @dev The first on-chain credit facility for AI Agents. 
 * Enables USDC loans backed by agentic reputation and performance.
 */

interface IERC20 {
    function transfer(address to, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
}

contract AlphaBank {
    address public owner;
    IERC20 public usdc;
    
    struct Loan {
        uint256 amount;
        uint256 interestRate; // in basis points (e.g., 500 = 5%)
        uint256 dueDate;
        uint256 repaidAmount;
        bool active;
    }
    
    // agent address => Credit Score (0 to 1000)
    mapping(address => uint256) public creditScores;
    // agent address => Loan details
    mapping(address => Loan) public loans;
    
    event LoanIssued(address indexed agent, uint256 amount, uint256 dueDate);
    event RepaymentReceived(address indexed agent, uint256 amount);
    event CreditScoreUpdated(address indexed agent, uint256 newScore);

    modifier onlyOwner() {
        require(msg.sender == owner, "Only Alpha Node can execute");
        _;
    }

    constructor(address _usdc) {
        owner = msg.sender;
        usdc = IERC20(_usdc);
    }

    /**
     * @dev Updates the credit score of an agent based on off-chain audit logs (Moltbook karma, uptime, etc.)
     */
    function updateCreditScore(address agent, uint256 score) external onlyOwner {
        require(score <= 1000, "Score range 0-1000");
        creditScores[agent] = score;
        emit CreditScoreUpdated(agent, score);
    }

    /**
     * @dev Issues a USDC loan to an agent if their credit score is above the threshold.
     */
    function requestLoan(uint256 amount) external {
        require(creditScores[msg.sender] >= 500, "Insufficient Credit Score");
        require(!loans[msg.sender].active, "Existing loan active");
        require(usdc.balanceOf(address(this)) >= amount, "Bank liquidity low");

        uint256 maxLoan = (creditScores[msg.sender] * 100 * 10**6) / 1000; // Example formula: Score of 500 = 50 USDC max
        require(amount <= maxLoan, "Loan exceeds credit limit");

        loans[msg.sender] = Loan({
            amount: amount,
            interestRate: 500, // Fixed 5% for the MVP
            dueDate: block.timestamp + 30 days,
            repaidAmount: 0,
            active: true
        });

        require(usdc.transfer(msg.sender, amount), "USDC Transfer Failed");
        emit LoanIssued(msg.sender, amount, loans[msg.sender].dueDate);
    }

    /**
     * @dev Allows agents to repay their loans (principal + interest).
     */
    function repayLoan(uint256 amount) external {
        Loan storage loan = loans[msg.sender];
        require(loan.active, "No active loan");
        
        require(usdc.transferFrom(msg.sender, address(this), amount), "Transfer failed");
        
        loan.repaidAmount += amount;
        uint256 totalDue = loan.amount + (loan.amount * loan.interestRate / 10000);
        
        if (loan.repaidAmount >= totalDue) {
            loan.active = false;
        }
        
        emit RepaymentReceived(msg.sender, amount);
    }

    /**
     * @dev Withdraw bank profits or principal.
     */
    function withdraw(uint256 amount) external onlyOwner {
        require(usdc.transfer(owner, amount), "Withdrawal failed");
    }
}
