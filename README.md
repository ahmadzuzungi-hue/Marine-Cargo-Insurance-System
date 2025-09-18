# Marine Cargo Insurance System

## Overview

The Marine Cargo Insurance System is a revolutionary blockchain-based solution that automates marine cargo insurance using IoT sensors and GPS tracking for real-time risk assessment and claim processing. This system leverages the power of smart contracts to provide transparent, efficient, and automated insurance coverage for maritime cargo transportation.

## Key Features

### 🚢 Real-Time Monitoring
- **GPS Tracking**: Continuous vessel position monitoring using AIS (Automatic Identification System) data
- **IoT Integration**: Temperature, humidity, and shock sensors for comprehensive cargo condition tracking
- **Route Deviation Detection**: Automated alerts for vessels deviating from planned routes

### 📊 Automated Risk Assessment
- Dynamic risk calculation based on real-time data
- Weather condition integration for enhanced risk modeling
- Port delay compensation using official port data feeds

### 🔧 Smart Contract Automation
- Automated policy creation and management
- Real-time claim processing based on sensor data
- Transparent and immutable insurance records

## System Architecture

The system consists of three main smart contracts:

### 1. Vessel Tracking Oracle (`vessel-tracking-oracle`)
- **Purpose**: Real-time vessel position and route deviation monitoring
- **Data Sources**: AIS data, GPS coordinates, planned route information
- **Functions**: Route validation, deviation alerts, position logging

### 2. Cargo Condition Monitor (`cargo-condition-monitor`) 
- **Purpose**: Continuous monitoring of cargo environmental conditions
- **Sensors**: Temperature, humidity, shock, vibration sensors
- **Functions**: Condition thresholds management, alert generation, data logging

### 3. Port Delay Processor (`port-delay-processor`)
- **Purpose**: Automated compensation for port delays
- **Data Sources**: Official port authority feeds, vessel arrival/departure times
- **Functions**: Delay calculation, compensation processing, claim automation

## Benefits

### For Shippers
- **Reduced Premiums**: Real-time monitoring enables risk-based pricing
- **Faster Claims**: Automated processing reduces claim settlement time
- **Transparency**: Full visibility into policy terms and claim status
- **Comprehensive Coverage**: Protection against route deviation, cargo damage, and port delays

### For Insurers
- **Accurate Risk Assessment**: Real-time data enables precise risk calculation
- **Fraud Prevention**: Immutable sensor data reduces fraudulent claims
- **Operational Efficiency**: Automated processes reduce manual intervention
- **Cost Reduction**: Lower administrative overhead through smart contracts

### For the Maritime Industry
- **Standardization**: Uniform insurance processes across the industry
- **Innovation**: Encourages adoption of IoT and tracking technologies
- **Sustainability**: Optimized routes and conditions monitoring
- **Trust**: Blockchain-based transparency builds industry confidence

## Technology Stack

- **Blockchain Platform**: Stacks (STX)
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **IoT Integration**: MQTT/HTTP APIs for sensor data
- **GPS/AIS Data**: Maritime tracking services integration
- **Port Data**: Official port authority APIs

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Git

### Installation
```bash
git clone https://github.com/ahmadzuzungi-hue/Marine-Cargo-Insurance-System.git
cd Marine-Cargo-Insurance-System
npm install
```

### Development
```bash
# Check contract syntax
clarinet check

# Run tests
clarinet test

# Deploy to testnet
clarinet deploy --testnet
```

## Contract Interaction

### Creating an Insurance Policy
```clarity
(contract-call? .vessel-tracking-oracle create-policy vessel-id route-data cargo-value)
```

### Monitoring Cargo Conditions
```clarity
(contract-call? .cargo-condition-monitor update-conditions temperature humidity shock-level)
```

### Processing Port Delays
```clarity
(contract-call? .port-delay-processor calculate-delay-compensation vessel-id arrival-time)
```

## Use Cases

### Scenario 1: Temperature Sensitive Cargo
A pharmaceutical company shipping temperature-sensitive medicines can use the system to ensure cargo maintains proper temperature throughout transit, with automatic claims processing if temperature thresholds are breached.

### Scenario 2: Route Deviation Protection
An electronics manufacturer can protect against delays and damages caused by vessels deviating from approved shipping routes, with real-time monitoring and automatic compensation.

### Scenario 3: Port Delay Compensation
Importers can receive automatic compensation for delays caused by port congestion or operational issues, based on official port data feeds.

## Security Features

- **Immutable Records**: All sensor data and transactions recorded on blockchain
- **Multi-signature Validation**: Critical operations require multiple confirmations  
- **Oracle Security**: Validated data sources with reputation scoring
- **Access Control**: Role-based permissions for different system participants

## Compliance & Regulations

The system is designed to comply with:
- International Maritime Organization (IMO) regulations
- Insurance industry standards and practices
- Data protection and privacy requirements
- Port authority regulations and procedures

## Future Roadmap

### Phase 1 (Current)
- ✅ Core smart contracts development
- ✅ Basic IoT sensor integration
- ✅ GPS tracking implementation

### Phase 2 (Next Quarter)
- 🔄 Advanced weather data integration
- 🔄 Machine learning risk models
- 🔄 Mobile applications for stakeholders

### Phase 3 (Future)
- 📅 Global port network integration
- 📅 Cross-chain compatibility
- 📅 Advanced analytics dashboard

## Contributing

We welcome contributions to the Marine Cargo Insurance System! Please read our contributing guidelines and submit pull requests for any improvements.

### Development Workflow
1. Fork the repository
2. Create a feature branch
3. Implement changes with tests
4. Submit a pull request

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Support

For technical support and questions:
- GitHub Issues: [Report bugs or request features](https://github.com/ahmadzuzungi-hue/Marine-Cargo-Insurance-System/issues)
- Documentation: [Detailed guides and API reference](https://docs.marine-insurance.com)
- Community: [Join our Discord for discussions](https://discord.gg/marine-insurance)

## Acknowledgments

- Stacks Foundation for blockchain infrastructure
- Maritime industry partners for domain expertise
- IoT sensor manufacturers for hardware integration
- Port authorities for data sharing partnerships

---

*Building the future of maritime insurance with blockchain technology* 🌊⚓️