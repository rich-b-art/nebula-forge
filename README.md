# NebulaForge Yield Orchestrator

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Clarity Version](https://img.shields.io/badge/Clarity-3.2-blue.svg)](https://docs.stacks.co/docs/clarity/)
[![Stacks](https://img.shields.io/badge/Stacks-Blockchain-orange.svg)](https://stacks.co/)

A sophisticated, non-custodial yield optimization protocol built on the Stacks blockchain that automatically routes user deposits to the highest-yielding strategies while maintaining strict risk and allocation controls.

## 🌟 Overview

NebulaForge is a programmatic vault system that intelligently manages yield-generating strategies across the Stacks ecosystem. Users deposit SIP-010 fungible tokens and receive proportional vault shares, while the protocol automatically allocates funds to optimal yield opportunities based on real-time APY analysis.

### Key Features

- **🔄 Automated Yield Optimization**: Dynamically allocates deposits to the highest-APY strategies
- **🛡️ Risk Management**: Configurable risk scores and allocation limits for each strategy
- **📊 Real-time Strategy Tracking**: Live monitoring of TVL, APY, and strategy performance
- **🔐 Non-custodial Architecture**: Users maintain control through share-based ownership
- **⚡ Emergency Controls**: Admin-controlled emergency shutdown capabilities
- **🎯 SIP-010 Compatibility**: Native support for all SIP-010 fungible tokens

## 🏗️ Architecture

### Core Components

```
┌─────────────────┐    ┌──────────────────┐    ┌─────────────────┐
│   User Deposits │───▶│  NebulaForge     │───▶│  Yield          │
│   (SIP-010)     │    │  Orchestrator    │    │  Strategies     │
└─────────────────┘    └──────────────────┘    └─────────────────┘
                              │
                              ▼
                       ┌──────────────────┐
                       │  Share Tokens    │
                       │  & TVL Tracking  │
                       └──────────────────┘
```

### Smart Contract Structure

- **Main Contract**: `contracts/nebula-forge.clar`
- **Token Standard**: SIP-010 Fungible Token Trait
- **Strategy Management**: Dynamic strategy addition and configuration
- **Share Accounting**: Proportional ownership tracking

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0+
- [Node.js](https://nodejs.org/) v18+
- [Git](https://git-scm.com/)

### Installation

1. **Clone the repository**

   ```bash
   git clone https://github.com/rich-b-art/nebula-forge.git
   cd nebula-forge
   ```

2. **Install dependencies**

   ```bash
   npm install
   ```

3. **Verify installation**

   ```bash
   clarinet check
   ```

### Development Setup

1. **Run tests**

   ```bash
   npm test
   ```

2. **Watch mode for continuous testing**

   ```bash
   npm run test:watch
   ```

3. **Generate test reports with coverage**

   ```bash
   npm run test:report
   ```

## 📖 Usage

### For Users

#### Depositing Tokens

```clarity
;; Deposit 1000 tokens into the vault
(contract-call? .nebula-forge deposit token-contract u1000)
```

#### Withdrawing Funds

```clarity
;; Withdraw using 500 share tokens
(contract-call? .nebula-forge withdraw token-contract u500)
```

#### Checking Balance

```clarity
;; Get user deposit information
(contract-call? .nebula-forge get-user-info tx-sender)
```

### For Administrators

#### Adding a New Strategy

```clarity
(contract-call? .nebula-forge add-strategy 
  u"Strategy Name"
  u"Protocol Name"
  u1000     ;; minimum deposit
  u100000   ;; maximum deposit
)
```

#### Updating Strategy APY

```clarity
(contract-call? .nebula-forge update-strategy-apy u1 u500) ;; 5% APY
```

#### Emergency Controls

```clarity
;; Toggle emergency shutdown
(contract-call? .nebula-forge toggle-emergency-shutdown)
```

## 🔧 Configuration

### Strategy Parameters

Each strategy includes the following configurable parameters:

| Parameter | Type | Description |
|-----------|------|-------------|
| `name` | string-utf8 | Human-readable strategy name |
| `protocol` | string-utf8 | Underlying protocol identifier |
| `enabled` | bool | Strategy active status |
| `tvl` | uint | Total value locked in strategy |
| `apy` | uint | Annual percentage yield (basis points) |
| `risk-score` | uint | Risk assessment score |
| `min-deposit` | uint | Minimum deposit amount |
| `max-deposit` | uint | Maximum deposit amount |

### Fee Structure

- **Performance Fee**: 2% (200 basis points)
- **Management Fee**: 1% (100 basis points)
- **Maximum Strategies**: 10 concurrent strategies

## 🧪 Testing

The project includes comprehensive test suites using Vitest and Clarinet SDK:

```bash
# Run all tests
npm test

# Run tests with coverage report
npm run test:report

# Watch mode for development
npm run test:watch
```

### Test Coverage Areas

- ✅ Deposit and withdrawal functionality
- ✅ Strategy management operations
- ✅ Share calculation accuracy
- ✅ Access control mechanisms
- ✅ Emergency shutdown procedures
- ✅ Edge cases and error handling

## 🔒 Security

### Audit Status

- [ ] External audit pending
- [x] Internal security review completed
- [x] Automated testing implemented

### Security Features

- **Access Control**: Owner-only administrative functions
- **Input Validation**: Comprehensive parameter checking
- **Emergency Shutdown**: Circuit breaker for critical situations
- **Token Verification**: Strict SIP-010 compliance enforcement
- **Share Accounting**: Precise mathematical calculations

### Known Limitations

⚠️ **Important Notice**: This is a reference implementation. Before production deployment:

- Conduct thorough external audits
- Review mathematical calculations for edge cases
- Implement additional slippage protection
- Add fee calculation mechanisms
- Consider governance mechanisms

## 📊 Contract Interface

### Public Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `deposit` | `token`, `amount` | Deposit tokens and receive shares |
| `withdraw` | `token`, `share-amount` | Redeem shares for underlying tokens |
| `add-strategy` | `name`, `protocol`, `min-deposit`, `max-deposit` | Add new yield strategy |
| `update-strategy-apy` | `strategy-id`, `new-apy` | Update strategy yield rate |
| `toggle-emergency-shutdown` | - | Enable/disable emergency mode |
| `set-token-contract` | `new-token` | Set accepted token contract |

### Read-Only Functions

| Function | Returns | Description |
|----------|---------|-------------|
| `get-strategy-info` | Strategy details | Retrieve strategy metadata |
| `get-user-info` | User deposit data | Get user's deposit and share info |
| `get-total-tvl` | uint | Total value locked across all strategies |
| `get-active-strategies` | Strategy list | List of enabled strategies |
| `calculate-best-strategy` | Strategy recommendation | Find optimal strategy for amount |

## 🤝 Contributing

We welcome contributions! Please follow these steps:

1. **Fork the repository**
2. **Create a feature branch**

   ```bash
   git checkout -b feature/amazing-feature
   ```

3. **Make your changes**
4. **Add tests for new functionality**
5. **Ensure all tests pass**

   ```bash
   npm test
   ```

6. **Commit with clear messages**

   ```bash
   git commit -m "Add amazing feature"
   ```

7. **Push to your fork**

   ```bash
   git push origin feature/amazing-feature
   ```

8. **Open a Pull Request**

### Development Guidelines

- Follow existing code style and conventions
- Add comprehensive tests for new features
- Update documentation for API changes
- Use clear, descriptive commit messages
- Ensure all CI checks pass

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙋‍♂️ Support

- **Documentation**: [Stacks Documentation](https://docs.stacks.co/)
- **Community**: [Stacks Discord](https://discord.gg/stacks)
- **Issues**: [GitHub Issues](https://github.com/rich-b-art/nebula-forge/issues)

## 🗺️ Roadmap

### Phase 1 (Current)

- [x] Core vault functionality
- [x] Basic strategy management
- [x] Share-based accounting
- [ ] External audit completion

### Phase 2 (Planned)

- [ ] Multi-token support
- [ ] Advanced fee mechanisms
- [ ] Governance implementation
- [ ] Strategy performance analytics

### Phase 3 (Future)

- [ ] Cross-chain yield opportunities
- [ ] Automated strategy discovery
- [ ] Advanced risk modeling
- [ ] Institutional features
