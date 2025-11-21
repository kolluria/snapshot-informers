#!/bin/bash

# Snapshot Informer Test Script
# This script automates testing of the snapshot informer by creating, updating, and deleting snapshots

set -e

KUBECONFIG="/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig"
NAMESPACE="snapshots"
TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_step() {
    echo -e "${BLUE}==>${NC} $1"
}

print_success() {
    echo -e "${GREEN}✓${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}⚠${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

# Function to wait for user input
wait_for_user() {
    echo -e "${YELLOW}Press Enter to continue...${NC}"
    read -r
}

# Function to check if namespace exists
check_namespace() {
    print_step "Checking if namespace '$NAMESPACE' exists..."
    if kubectl --kubeconfig="$KUBECONFIG" get namespace "$NAMESPACE" &> /dev/null; then
        print_success "Namespace '$NAMESPACE' exists"
    else
        print_error "Namespace '$NAMESPACE' does not exist. Please create it first."
        exit 1
    fi
}

# Function to check if informer is running
check_informer() {
    print_warning "Make sure the snapshot-informer is running in another terminal!"
    print_warning "Run: cd /Users/vsatyanaraya/src/github.com/snapshot-informer && go run main.go"
    wait_for_user
}

# Function to cleanup existing test resources
cleanup() {
    print_step "Cleaning up existing test resources..."
    
    # Delete snapshots
    kubectl --kubeconfig="$KUBECONFIG" delete volumesnapshot -n "$NAMESPACE" -l app=snapshot-test --ignore-not-found=true
    sleep 2
    
    # Delete PVCs
    kubectl --kubeconfig="$KUBECONFIG" delete pvc -n "$NAMESPACE" -l app=snapshot-test --ignore-not-found=true
    
    print_success "Cleanup complete"
}

# Test 1: Create PVCs
test_create_pvcs() {
    print_step "TEST 1: Creating PVCs..."
    kubectl --kubeconfig="$KUBECONFIG" apply -f "$TESTS_DIR/01-pvcs.yaml"
    
    print_step "Waiting for PVCs to be bound (this may take a moment)..."
    kubectl --kubeconfig="$KUBECONFIG" wait --for=jsonpath='{.status.phase}'=Bound \
        pvc/test-pvc-1 pvc/test-pvc-2 pvc/test-pvc-3 pvc/test-pvc-4 pvc/test-pvc-5 \
        -n "$NAMESPACE" --timeout=120s || true
    
    print_success "PVCs created"
    kubectl --kubeconfig="$KUBECONFIG" get pvc -n "$NAMESPACE" -l app=snapshot-test
    wait_for_user
}

# Test 2: Create initial snapshots (Test ADD events)
test_create_snapshots() {
    print_step "TEST 2: Creating initial snapshots (watch for ADD events in informer)..."
    kubectl --kubeconfig="$KUBECONFIG" apply -f "$TESTS_DIR/02-snapshots-initial.yaml"
    
    print_success "Snapshots created - Check informer output for ADD events"
    kubectl --kubeconfig="$KUBECONFIG" get volumesnapshot -n "$NAMESPACE"
    
    print_step "Waiting 10 seconds for snapshots to be processed..."
    sleep 10
    wait_for_user
}

# Test 3: Create batch snapshots (Test multiple ADD events)
test_batch_snapshots() {
    print_step "TEST 3: Creating batch snapshots (watch for multiple ADD events)..."
    kubectl --kubeconfig="$KUBECONFIG" apply -f "$TESTS_DIR/03-snapshots-batch.yaml"
    
    print_success "Batch snapshots created - Check informer output for ADD events"
    kubectl --kubeconfig="$KUBECONFIG" get volumesnapshot -n "$NAMESPACE"
    
    print_step "Waiting 10 seconds for snapshots to be processed..."
    sleep 10
    wait_for_user
}

# Test 4: Update snapshots (Test UPDATE events)
test_update_snapshots() {
    print_step "TEST 4: Updating snapshots (watch for UPDATE events in informer)..."
    kubectl --kubeconfig="$KUBECONFIG" apply -f "$TESTS_DIR/04-snapshots-update.yaml"
    
    print_success "Snapshots updated - Check informer output for UPDATE events"
    kubectl --kubeconfig="$KUBECONFIG" get volumesnapshot -n "$NAMESPACE" --show-labels
    
    print_step "Waiting 10 seconds for updates to be processed..."
    sleep 10
    wait_for_user
}

# Test 5: Patch snapshot annotations (Test UPDATE events)
test_patch_snapshots() {
    print_step "TEST 5: Patching snapshot annotations (watch for UPDATE events)..."
    
    kubectl --kubeconfig="$KUBECONFIG" annotate volumesnapshot snapshot-3 \
        -n "$NAMESPACE" test-patch="patched-at-$(date +%s)" --overwrite
    
    print_success "Snapshot patched - Check informer output for UPDATE event"
    kubectl --kubeconfig="$KUBECONFIG" get volumesnapshot snapshot-3 -n "$NAMESPACE" -o yaml | grep -A 5 annotations
    
    print_step "Waiting 5 seconds..."
    sleep 5
    wait_for_user
}

# Test 6: Delete individual snapshot (Test DELETE event)
test_delete_single_snapshot() {
    print_step "TEST 6: Deleting a single snapshot (watch for DELETE event)..."
    
    kubectl --kubeconfig="$KUBECONFIG" delete volumesnapshot snapshot-batch-1 -n "$NAMESPACE"
    
    print_success "Snapshot deleted - Check informer output for DELETE event"
    kubectl --kubeconfig="$KUBECONFIG" get volumesnapshot -n "$NAMESPACE"
    
    print_step "Waiting 5 seconds..."
    sleep 5
    wait_for_user
}

# Test 7: Delete multiple snapshots (Test multiple DELETE events)
test_delete_multiple_snapshots() {
    print_step "TEST 7: Deleting multiple snapshots (watch for multiple DELETE events)..."
    
    kubectl --kubeconfig="$KUBECONFIG" delete volumesnapshot snapshot-1 snapshot-2 -n "$NAMESPACE"
    
    print_success "Snapshots deleted - Check informer output for DELETE events"
    kubectl --kubeconfig="$KUBECONFIG" get volumesnapshot -n "$NAMESPACE"
    
    print_step "Waiting 5 seconds..."
    sleep 5
    wait_for_user
}

# Test 8: Delete all remaining snapshots
test_cleanup_all() {
    print_step "TEST 8: Cleaning up all remaining snapshots..."
    
    kubectl --kubeconfig="$KUBECONFIG" delete volumesnapshot -n "$NAMESPACE" -l app=snapshot-test
    
    print_success "All snapshots deleted"
    kubectl --kubeconfig="$KUBECONFIG" get volumesnapshot -n "$NAMESPACE"
    
    print_step "Waiting 5 seconds..."
    sleep 5
}

# Main test execution
main() {
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE}Snapshot Informer Test Suite${NC}"
    echo -e "${BLUE}========================================${NC}"
    echo ""
    
    check_namespace
    check_informer
    
    echo ""
    print_warning "This script will:"
    print_warning "  1. Clean up existing test resources"
    print_warning "  2. Create PVCs"
    print_warning "  3. Create snapshots (ADD events)"
    print_warning "  4. Update snapshots (UPDATE events)"
    print_warning "  5. Delete snapshots (DELETE events)"
    echo ""
    
    read -p "Do you want to proceed? (y/n) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        print_error "Test cancelled"
        exit 1
    fi
    
    echo ""
    cleanup
    echo ""
    
    test_create_pvcs
    test_create_snapshots
    test_batch_snapshots
    test_update_snapshots
    test_patch_snapshots
    test_delete_single_snapshot
    test_delete_multiple_snapshots
    test_cleanup_all
    
    echo ""
    echo -e "${GREEN}========================================${NC}"
    echo -e "${GREEN}All tests completed!${NC}"
    echo -e "${GREEN}========================================${NC}"
    echo ""
    print_step "Cleaning up PVCs..."
    kubectl --kubeconfig="$KUBECONFIG" delete pvc -n "$NAMESPACE" -l app=snapshot-test
    print_success "Test suite finished"
}

# Run main function
main

