
A decentralized air quality monitoring system built on the Stacks blockchain using Clarity smart contracts. This platform empowers citizens to contribute atmospheric data through sensor readings, creating a transparent and verifiable environmental monitoring network.

## Overview

The Clean Air Monitoring Network enables individuals and organizations to submit air quality measurements from their sensors. Each submission includes particulate matter levels (PM2.5, PM10), gas concentrations (CO2, NO2, O3), temperature, humidity, and geographic coordinates. The blockchain ensures data immutability and transparency while rewarding contributors for maintaining network participation.

## Key Features

### Data Submission System
- Citizens register as verified contributors with sensor credentials
- Submit comprehensive air quality readings with timestamps
- Automatic validation of measurement ranges and parameters
- Unique submission tracking with sequential IDs

### Sensor Oracle Integration
- Authorized sensor oracles validate submitted data
- Multi-oracle verification system for accuracy
- Oracle reputation tracking and performance metrics
- Decentralized validation prevents single point of failure

### Reward Mechanism
- Contributors earn tokens for verified submissions
- Bonus rewards for sustained participation streaks
- Oracle nodes receive validation fees
- Transparent reward distribution on-chain

### Data Quality Management
- Dispute resolution system for questionable readings
- Community-driven data quality flags
- Historical submission tracking per contributor
- Geographic clustering for location-based analysis

### Analytics & Monitoring
- Real-time air quality index calculations
- Historical trend analysis capabilities
- Location-based data aggregation
- Contributor performance statistics

## Smart Contract Architecture

The `air-quality-monitor.clar` contract manages:

- **Contributor Registry**: Maintains sensor operator profiles and credentials
- **Submission Storage**: Stores all air quality measurements with full metadata
- **Oracle Validation**: Tracks verification status from authorized oracles
- **Reward Distribution**: Automated token allocation for verified data
- **Data Queries**: Public read functions for transparency
- **Administrative Controls**: Contract owner functions for governance

## Data Parameters

Each air quality submission captures:

- **Particulate Matter**: PM2.5 and PM10 concentrations (µg/m³)
- **Gas Measurements**: CO2 (ppm), NO2 (ppb), O3 (ppb)
- - **Environmental**: Temperature (°C), humidity (%)
- **Location**: Latitude/longitude coordinates (decimal degrees × 10^6)
- **Temporal**: Block height timestamp
- **Validation**: Oracle verification status

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet for deployment

### Installation

```bash
# Clone repository
git clone <repository-url>
cd clean-air-monitoring-network

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test
```

### Contract Deployment

```bash
# Deploy to devnet
clarinet integrate

# Deploy to testnet/mainnet
clarinet deploy --testnet
```

## Usage Examples

### Register as Contributor
```clarity
(contract-call? .air-quality-monitor register-contributor 
  "AirSense Pro 3000" 
  "Citizen Science Initiative")
```

### Submit Air Quality Data
```clarity
(contract-call? .air-quality-monitor submit-reading
  u25    ;; PM2.5
  u45    ;; PM10
  u420   ;; CO2
  u35    ;; NO2
  u50    ;; O3
  u22    ;; Temperature
  u65    ;; Humidity
  374500000  ;; Latitude
  -1221500000) ;; Longitude
```

### Validate Submission (Oracle)
```clarity
(contract-call? .air-quality-monitor validate-submission u1 true)
```

### Query Data
```clarity
(contract-call? .air-quality-monitor get-submission u1)
(contract-call? .air-quality-monitor get-contributor-stats tx-sender)
```

## Security Considerations

- Only authorized oracles can validate submissions
- Contributors cannot validate their own data
- Dispute period allows community review before finalization
- Owner functions restricted to contract deployer
- Range validation prevents nonsensical data entries

## Reward Economics

- Base reward per verified submission: 100 tokens
- Streak bonus: +10 tokens per consecutive day (max 50)
- Oracle validation fee: 5 tokens per verification
- Dispute resolution rewards for successful challenges

## Future Enhancements

- Integration with IoT sensor networks
- Machine learning anomaly detection
- Cross-chain oracle aggregation
- Mobile application interfaces
- Public API for data access
- Geographic heat mapping visualization

## Contributing

Community contributions are welcome. Please submit pull requests with detailed descriptions and ensure all tests pass before submission.

## License

MIT License - See LICENSE file for details

## Contact

For questions, support, or partnership inquiries, please open an issue on GitHub.

---

Built with Clarity on Stacks blockchain for a cleaner, more transparent future.
