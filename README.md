# 🤝 Decentralized Escrow for Freelancers

A secure, trustless escrow smart contract built on Stacks blockchain that protects both clients and freelancers through milestone-based payments.

## ✨ Features

- 💰 **Secure Fund Deposits**: Clients deposit STX tokens safely into escrow
- 🎯 **Milestone-Based Releases**: Payments released only after client approval
- 🔒 **Dispute Resolution**: Built-in arbitration system for conflicts
- ⚡ **Multiple Milestones**: Support for up to 10 milestones per project
- 🚫 **Cancellation Protection**: Clients can cancel and recover remaining funds

## 🚀 Quick Start

### Creating an Escrow

```clarity
(contract-call? .escrow create-escrow 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 
  (list "Design mockups" "Develop frontend" "Deploy application")
  (list u1000000 u2000000 u1500000))
```

### Approving a Milestone

```clarity
(contract-call? .escrow approve-milestone u1 u0)
```

### Completing a Milestone

```clarity
(contract-call? .escrow complete-milestone u1 u0)
```

## 📋 Contract Functions

### 🔧 Public Functions

| Function | Description | Who Can Call |
|----------|-------------|--------------|
| `create-escrow` | Create new escrow with milestones | Anyone (becomes client) |
| `approve-milestone` | Approve completed milestone | Client only |
| `complete-milestone` | Claim payment for approved milestone | Freelancer only |
| `cancel-escrow` | Cancel escrow and refund remaining | Client only |
| `dispute-escrow` | Initiate dispute process | Client or Freelancer |
| `resolve-dispute` | Resolve disputed escrow | Contract owner only |

### 📖 Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-escrow` | Get escrow details by ID |
| `get-milestone` | Get milestone details |
| `get-escrow-balance` | Get remaining escrow balance |
| `get-next-escrow-id` | Get next available escrow ID |

## 🔄 Workflow

1. **📝 Project Setup**: Client creates escrow with milestone descriptions and amounts
2. **💸 Fund Deposit**: Client's STX tokens are locked in contract
3. **🏗️ Work Phase**: Freelancer completes milestones
4. **✅ Approval**: Client approves completed milestones
5. **💰 Payment**: Freelancer claims payment for approved milestones
6. **🎉 Completion**: Process repeats until all milestones are done

## ⚠️ Error Codes

- `u100`: Not authorized
- `u101`: Escrow not found
- `u102`: Invalid amount
- `u103`: Escrow already exists
- `u104`: Insufficient funds
- `u105`: Milestone not found
- `u106`: Milestone already approved
- `u107`: Escrow completed
- `u108`: Not client
- `u109`: Not freelancer
- `u110`: Invalid status

## 🛡️ Security Features

- **🔐 Principal Verification**: Only authorized parties can perform actions
- **💎 Immutable Milestones**: Milestone details cannot be changed after creation
- **⏰ Block Height Tracking**: All escrows timestamped with creation block
- **🎯 Status Management**: Clear escrow states prevent invalid operations

## 🧪 Testing

```bash
clarinet test
```

## 📱 Deployment

```bash
clarinet deploy
```

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch
3. Commit your changes
4. Push to the branch
5. Create a Pull Request

## 📄 License

MIT License - feel free to use this contract for your freelancing platform!

---

Built with ❤️ for the decentralized freelancing ecosystem
