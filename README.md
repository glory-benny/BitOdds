# BitOdds Protocol

## Decentralized Bitcoin Price Discovery Engine

[![Clarity Version](https://img.shields.io/badge/Clarity-v3-blue.svg)](https://docs.stacks.co/clarity)
[![License](https://img.shields.io/badge/License-ISC-green.svg)](LICENSE)
[![Test Status](https://img.shields.io/badge/Tests-Passing-brightgreen.svg)](tests/)

A sophisticated decentralized prediction market built on Stacks that transforms Bitcoin price speculation into a transparent, community-driven consensus mechanism. Participants stake STX tokens to predict BTC price movements, creating liquid prediction pools that reward accurate forecasters while penalizing incorrect predictions.

## 🎯 Core Features

- **Time-bounded prediction markets** with oracle price settlements
- **Proportional reward distribution** based on position sizes
- **Transparent on-chain governance** with configurable parameters
- **Economic incentives** aligned with prediction accuracy
- **Permissionless market creation** and participation

## 🏗️ Architecture Overview

The BitOdds Protocol operates as a decentralized prediction market where users can stake STX tokens on Bitcoin price movements. The protocol uses a transparent pool-based system where winners share the losers' stakes proportionally.

### Key Components

1. **Market Administration**: Contract owner creates time-bounded prediction markets
2. **Position Management**: Users submit predictions by staking STX tokens
3. **Oracle Integration**: External price feeds settle market outcomes
4. **Reward Distribution**: Winners claim proportional rewards from losing pools
5. **Protocol Governance**: Configurable parameters and treasury management

## 📊 Market Mechanics

### Market Lifecycle

1. **Initialization**: Market creator sets opening price, start/end blocks
2. **Prediction Phase**: Users stake STX on "bull" (price up) or "bear" (price down)
3. **Settlement**: Oracle provides closing price after market expiration
4. **Reward Distribution**: Winners claim proportional rewards from total pool

### Reward Calculation

```text
Total Pool = Bull Pool + Bear Pool
Winning Pool = Pool of correct predictions
User Reward = (User Stake / Winning Pool) × Total Pool × (1 - Protocol Fee)
```

## 🚀 Quick Start

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0+
- [Node.js](https://nodejs.org/) v18+
- [Stacks CLI](https://docs.stacks.co/stacks-cli)

### Installation

1. Clone the repository:

```bash
git clone <repository-url>
cd BitOdds
```

2. Install dependencies:

```bash
npm install
```

3. Run tests:

```bash
npm test
```

4. Check contracts:

```bash
clarinet check
```

## 🧪 Testing

The protocol includes comprehensive test coverage using Vitest and Clarinet SDK:

```bash
# Run all tests
npm test

# Run tests with coverage report
npm run test:report

# Watch mode for development
npm run test:watch
```

## 📝 Contract Interface

### Core Functions

#### Market Administration

```clarity
;; Create a new prediction market
(define-public (initialize-market 
  (opening-price uint) 
  (start-height uint) 
  (end-height uint)))

;; Settle market with oracle price
(define-public (settle-market 
  (market-id uint) 
  (closing-price uint)))
```

#### User Operations

```clarity
;; Submit a price prediction
(define-public (submit-prediction 
  (market-id uint) 
  (direction (string-ascii 4)) 
  (stake-amount uint)))

;; Claim rewards after settlement
(define-public (claim-rewards (market-id uint)))
```

#### Read-Only Functions

```clarity
;; Get market information
(define-read-only (get-market-info (market-id uint)))

;; Get user position
(define-read-only (get-participant-position 
  (market-id uint) 
  (participant principal)))

;; Get protocol configuration
(define-read-only (get-protocol-config))
```

### Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | ERR-UNAUTHORIZED | Insufficient permissions |
| u101 | ERR-NOT-FOUND | Resource not found |
| u102 | ERR-INVALID-POSITION | Invalid position parameters |
| u103 | ERR-MARKET-INACTIVE | Market not active |
| u104 | ERR-REWARDS-CLAIMED | Rewards already claimed |
| u105 | ERR-INSUFFICIENT-FUNDS | Insufficient balance |
| u106 | ERR-INVALID-INPUT | Invalid input parameters |
| u107 | ERR-MARKET-PENDING | Market not ready for settlement |
| u108 | ERR-MARKET-EXPIRED | Market has expired |
| u109 | ERR-ALREADY-SETTLED | Market already settled |

## ⚙️ Configuration

### Protocol Parameters

- **Minimum Position**: 1 STX (1,000,000 µSTX)
- **Protocol Fee**: 2% of winnings
- **Oracle Address**: Configurable by contract owner

### Governance Functions

```clarity
;; Update oracle address
(define-public (configure-oracle (new-oracle principal)))

;; Configure minimum position size
(define-public (configure-minimum-position (new-minimum uint)))

;; Adjust protocol fee rate (max 100%)
(define-public (configure-fee-rate (new-rate uint)))

;; Withdraw protocol treasury
(define-public (withdraw-treasury (amount uint)))
```

## 🔒 Security Considerations

### Access Control

- Market creation restricted to contract owner
- Oracle settlement requires authorized oracle address
- Treasury functions protected by owner-only access

### Economic Security

- Minimum position requirements prevent spam
- Protocol fees ensure sustainability
- Time-bounded markets prevent indefinite exposure

### Technical Security

- Comprehensive input validation
- Safe arithmetic operations
- Proper error handling throughout

## 🌐 Network Configuration

The protocol supports multiple Stacks networks:

- **Devnet**: Local development and testing
- **Testnet**: Public testing environment  
- **Mainnet**: Production deployment

Configuration files are located in the `settings/` directory.

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Write comprehensive tests for new functionality
4. Ensure all tests pass (`npm test`)
5. Run contract checks (`clarinet check`)
6. Commit your changes (`git commit -m 'Add amazing feature'`)
7. Push to the branch (`git push origin feature/amazing-feature`)
8. Open a Pull Request

### Development Guidelines

- Follow Clarity best practices
- Maintain comprehensive test coverage
- Document all public functions
- Use descriptive error messages
- Implement proper access controls

## 📄 License

This project is licensed under the ISC License - see the [LICENSE](LICENSE) file for details.

## 🔗 Links

- [Stacks Documentation](https://docs.stacks.co/)
- [Clarity Language Reference](https://docs.stacks.co/clarity)
- [Clarinet Documentation](https://github.com/hirosystems/clarinet)
- [Stacks Explorer](https://explorer.stacks.co/)
