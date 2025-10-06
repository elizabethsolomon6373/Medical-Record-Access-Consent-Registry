# 🏥 Medical Record Access Consent Registry

A blockchain-based smart contract system that empowers patients to control access to their medical records through on-chain permissions. Healthcare providers can securely query access tokens to retrieve authorized medical data.

## 🌟 Features

- 👤 **Patient Registration**: Patients can register themselves in the system
- 🏥 **Healthcare Provider Registration**: Medical professionals can register and get verified
- 🔐 **Granular Access Control**: Patients grant specific access levels with expiration times
- 📋 **Access Logging**: All access attempts are logged on-chain for transparency
- ⏰ **Time-based Permissions**: Access tokens automatically expire after specified duration
- 🔄 **Permission Management**: Patients can revoke or extend access as needed

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Basic understanding of Clarity smart contracts

### Installation

```bash
clarinet new medical-consent-registry
cd medical-consent-registry
```

Copy the contract code into `contracts/Medical-Record-Access-Consent-Registry.clar`

## 📖 Usage

### For Patients

#### 1. Register as a Patient
```clarity
(contract-call? .Medical-Record-Access-Consent-Registry register-patient "John Doe")
```

#### 2. Grant Access to Healthcare Provider
```clarity
(contract-call? .Medical-Record-Access-Consent-Registry 
  grant-access 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 
  u720  ;; 720 blocks duration
  "full-access" 
  "abc123hash456")
```

#### 3. Revoke Access
```clarity
(contract-call? .Medical-Record-Access-Consent-Registry 
  revoke-access 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### For Healthcare Providers

#### 1. Register as Healthcare Provider
```clarity
(contract-call? .Medical-Record-Access-Consent-Registry 
  register-healthcare-provider 
  "City General Hospital" 
  "LIC123456")
```

#### 2. Access Medical Records
```clarity
(contract-call? .Medical-Record-Access-Consent-Registry 
  access-medical-record 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### For Contract Owner

#### Verify Healthcare Provider
```clarity
(contract-call? .Medical-Record-Access-Consent-Registry 
  verify-healthcare-provider 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

## 🔍 Read-Only Functions

- `get-patient-info`: Get patient registration details
- `get-provider-info`: Get healthcare provider information
- `get-access-permission`: Check specific access permissions
- `check-access-validity`: Verify if access is currently valid
- `get-access-log`: Retrieve access log entries
- `get-total-logs`: Get total number of logged events

## 🛡️ Security Features

- ✅ Only verified healthcare providers can access records
- ✅ Time-based access expiration
- ✅ Patient-controlled permission management
- ✅ Comprehensive access logging
- ✅ Prevention of self-access attempts

## 📊 Access Levels

The contract supports flexible access levels (examples):
- `"read-only"`: View medical records only
- `"full-access"`: Complete medical record access
- `"emergency"`: Emergency access permissions
- `"specialist"`: Specialist consultation access

## 🔗 Integration

This contract is designed to work with off-chain medical record systems. The `record-hash` field can store:
- IPFS hashes pointing to encrypted medical data
- Database record identifiers
- Encrypted data location pointers

## 🧪 Testing

Run the test suite:
```bash
clarinet test
```

## 📄 License

This project is licensed under the MIT License.

## 🤝 Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

---

*Built with ❤️ for better healthcare data management*
```

## Git Commit Message
```
feat: implement medical record access consent registry smart contract
```

## GitHub Pull Request Title
```
🏥 Add Medical Record Access Consent Registry Smart Contract
```

## GitHub Pull Request Description
```markdown
## Summary
This PR introduces a comprehensive Medical Record Access Consent Registry smart contract that enables patients to control access to their medical records through blockchain-based permissions.

## What's Added
- **Patient & Healthcare Provider Registration System**
- **Granular Access Control with Time-based Expiration**
- **Permission Management (Grant/Revoke/Extend)**
- **Comprehensive Access Logging**
- **Security Features & Validation**

## Key Features
✅ Patient-controlled medical record access
✅ Healthcare provider verification system
✅ Time-based access permissions
✅ Complete audit trail of all access attempts
✅ Flexible access levels and duration controls

## Contract Functions
- Registration functions for patients and providers
- Access management (grant, revoke, extend permissions)
- Secure record access with validation
- Comprehensive read-only query functions

## Security Considerations
- Only verified healthcare providers can access records
- Automatic permission expiration
- Prevention of unauthorized access attempts
- Complete transparency through on-chain logging

This implementation provides a solid foundation for decentralized healthcare data management while maintaining patient privacy and control.
