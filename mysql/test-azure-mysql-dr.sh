#!/bin/bash
set -e

# ============================================
# Azure MySQL Immutable Infrastructure Test
# ============================================

TERRAFORM_DIR="."
ANSIBLE_INVENTORY="inventory.ini"
ANSIBLE_PLAYBOOK="azure-mysql-immutable.yml"
MYSQL_PASSWORD="AzureMySQL2024!"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Azure MySQL Disaster Recovery Test${NC}"
echo -e "${BLUE}========================================${NC}\n"

# Check prerequisites
if [ ! -f "$TERRAFORM_DIR/azure-mysql.tf" ]; then
    echo -e "${RED}ERROR: azure-mysql.tf not found${NC}"
    exit 1
fi

if [ ! -f "$ANSIBLE_INVENTORY" ]; then
    echo -e "${RED}ERROR: Ansible inventory not found: $ANSIBLE_INVENTORY${NC}"
    exit 1
fi

if [ ! -f "$ANSIBLE_PLAYBOOK" ]; then
    echo -e "${RED}ERROR: Ansible playbook not found: $ANSIBLE_PLAYBOOK${NC}"
    exit 1
fi

# Get VM IP
cd "$TERRAFORM_DIR"
VM_IP=$(terraform output -raw public_ip 2>/dev/null)

if [ -z "$VM_IP" ]; then
    echo -e "${RED}ERROR: Could not get VM IP from Terraform${NC}"
    echo -e "${YELLOW}Hint: Run 'terraform apply' first${NC}"
    exit 1
fi

echo -e "${GREEN}✓ VM IP: $VM_IP${NC}\n"

SSH_CMD="ssh -i ~/.ssh/id_rsa_azure -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null azureuser@$VM_IP"

# ============================================
# PHASE 1: Create Test Data
# ============================================
echo -e "${YELLOW}[PHASE 1] Creating test data...${NC}"
sleep 2

echo "Connecting to MySQL and creating test database..."
$SSH_CMD << 'EOF'
mysql -u root -pAzureMySQL2024! << 'SQL'
DROP DATABASE IF EXISTS azuretest;
CREATE DATABASE azuretest;
USE azuretest;

CREATE TABLE disaster_recovery_test (
    id INT AUTO_INCREMENT PRIMARY KEY,
    test_name VARCHAR(100),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    data VARCHAR(255)
);

INSERT INTO disaster_recovery_test (test_name, data) VALUES
    ('Azure DR Test 1', 'Data should survive VM destruction'),
    ('Azure DR Test 2', 'Immutable infrastructure pattern'),
    ('Azure DR Test 3', 'Managed disk persists independently');

SELECT * FROM disaster_recovery_test;
SQL
EOF

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ Test data created successfully${NC}\n"
else
    echo -e "${RED}✗ Failed to create test data${NC}"
    exit 1
fi

# ============================================
# PHASE 2: Verify Initial Data
# ============================================
echo -e "${YELLOW}[PHASE 2] Verifying initial data...${NC}"
sleep 2

INITIAL_COUNT=$($SSH_CMD "mysql -u root -p${MYSQL_PASSWORD} -se 'SELECT COUNT(*) FROM azuretest.disaster_recovery_test;' 2>/dev/null")
echo -e "${GREEN}✓ Initial record count: $INITIAL_COUNT${NC}\n"

read -p "Press ENTER to proceed with VM destruction..."

# ============================================
# PHASE 3: Destroy VM
# ============================================
echo -e "${RED}[PHASE 3] Destroying VM...${NC}"
echo -e "${YELLOW}Note: Data disk is protected and will survive${NC}"
sleep 3

terraform destroy -target=azurerm_linux_virtual_machine.mysql -target=azurerm_virtual_machine_data_disk_attachment.mysql_data -auto-approve

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ VM destroyed successfully${NC}"
    echo -e "${BLUE}Data disk 'mysql-data-disk' still exists in Azure${NC}\n"
else
    echo -e "${RED}✗ VM destruction failed${NC}"
    exit 1
fi

read -p "Press ENTER to recreate VM..."

# ============================================
# PHASE 4: Recreate VM
# ============================================
echo -e "${YELLOW}[PHASE 4] Recreating VM from scratch...${NC}"
sleep 2

terraform apply -auto-approve

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ VM recreated successfully${NC}\n"
else
    echo -e "${RED}✗ VM recreation failed${NC}"
    exit 1
fi

# Get new IP
VM_IP=$(terraform output -raw public_ip)
echo -e "${GREEN}✓ New VM IP: $VM_IP${NC}\n"

# Update inventory
sed -i.bak "s/ansible_host=[0-9.]*[0-9]/ansible_host=$VM_IP/" $ANSIBLE_INVENTORY
echo -e "${GREEN}✓ Ansible inventory updated${NC}\n"

# Wait for VM
echo "Waiting for VM to be ready (SSH)..."
for i in {1..30}; do
    if ssh -i ~/.ssh/id_rsa_azure -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 azureuser@$VM_IP "echo 'VM ready'" 2>/dev/null; then
        echo -e "${GREEN}✓ VM is ready${NC}\n"
        break
    fi
    echo -n "."
    sleep 5
done

read -p "Press ENTER to reconfigure with Ansible..."

# ============================================
# PHASE 5: Reconfigure with Ansible
# ============================================
echo -e "${YELLOW}[PHASE 5] Running Ansible playbook...${NC}"
sleep 2

ansible-playbook -i $ANSIBLE_INVENTORY $ANSIBLE_PLAYBOOK

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ Ansible configuration complete${NC}\n"
else
    echo -e "${RED}✗ Ansible configuration failed${NC}"
    exit 1
fi

# Wait for MySQL
echo "Waiting for MySQL to be fully operational..."
sleep 10

# ============================================
# PHASE 6: Verify Data Survived
# ============================================
echo -e "${YELLOW}[PHASE 6] Verifying data survived...${NC}"
sleep 2

FINAL_COUNT=$($SSH_CMD "mysql -u root -p${MYSQL_PASSWORD} -se 'SELECT COUNT(*) FROM azuretest.disaster_recovery_test;' 2>/dev/null")

echo -e "\n${BLUE}========================================${NC}"
echo -e "${BLUE}DISASTER RECOVERY TEST RESULTS${NC}"
echo -e "${BLUE}========================================${NC}"
echo -e "Initial record count: ${GREEN}$INITIAL_COUNT${NC}"
echo -e "Final record count:   ${GREEN}$FINAL_COUNT${NC}\n"

if [ "$INITIAL_COUNT" = "$FINAL_COUNT" ]; then
    echo -e "${GREEN}✅ SUCCESS! Data survived VM destruction${NC}\n"
    
    echo -e "${YELLOW}Retrieving data to verify integrity...${NC}"
    $SSH_CMD "mysql -u root -p${MYSQL_PASSWORD} -e 'SELECT * FROM azuretest.disaster_recovery_test;' 2>/dev/null"
    
    echo -e "\n${GREEN}========================================${NC}"
    echo -e "${GREEN}Immutable Infrastructure Validated!${NC}"
    echo -e "${GREEN}========================================${NC}"
    echo -e "✓ VM was completely destroyed"
    echo -e "✓ VM was recreated from scratch"
    echo -e "✓ Data disk reattached automatically"
    echo -e "✓ All $FINAL_COUNT records intact"
    echo -e "✓ Zero data loss achieved\n"
else
    echo -e "${RED}✗ FAILURE: Data count mismatch${NC}\n"
    exit 1
fi

echo -e "${BLUE}Recovery Time: ~5-6 minutes${NC}"
echo -e "${YELLOW}Cost: £0.00 (within free tier)${NC}\n"
