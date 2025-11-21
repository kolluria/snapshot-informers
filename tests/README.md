# Snapshot Informer Testing Guide

This directory contains test manifests and scripts to verify the snapshot informer functionality.

## Test Resources

### Configuration
- **Storage Class**: `wcpglobal-storage-profile`
- **VolumeSnapshotClass**: `volumesnapshotclass-delete`
- **Namespace**: `snapshots`

## Test Files

### 1. `01-pvcs.yaml`
Creates 5 test PVCs that will be used as sources for snapshots:
- `test-pvc-1` (1Gi)
- `test-pvc-2` (2Gi)
- `test-pvc-3` (5Gi)
- `test-pvc-4` (1Gi)
- `test-pvc-5` (1Gi)

### 2. `02-snapshots-initial.yaml`
Creates 3 initial snapshots to test **ADD events**:
- `snapshot-1` (from test-pvc-1)
- `snapshot-2` (from test-pvc-2)
- `snapshot-3` (from test-pvc-3)

### 3. `03-snapshots-batch.yaml`
Creates 2 additional snapshots to test **multiple ADD events**:
- `snapshot-batch-1` (from test-pvc-4)
- `snapshot-batch-2` (from test-pvc-5)

### 4. `04-snapshots-update.yaml`
Updates existing snapshots to test **UPDATE events**:
- Updates labels and annotations on snapshot-1 and snapshot-2

### 5. `run-tests.sh`
Automated test script that orchestrates all test scenarios.

## Prerequisites

1. **Namespace exists**:
   ```bash
   kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig get namespace snapshots
   ```
   
   If it doesn't exist, create it:
   ```bash
   kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig create namespace snapshots
   ```

2. **Storage Class exists**:
   ```bash
   kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig get storageclass wcpglobal-storage-profile
   ```

3. **VolumeSnapshotClass exists**:
   ```bash
   kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig get volumesnapshotclass volumesnapshotclass-delete
   ```

## Running Tests

### Option 1: Automated Test Script (Recommended)

1. **Terminal 1**: Start the snapshot informer
   ```bash
   cd /Users/vsatyanaraya/src/github.com/snapshot-informer
   go run main.go
   ```

2. **Terminal 2**: Run the test script
   ```bash
   cd /Users/vsatyanaraya/src/github.com/snapshot-informer/tests
   ./run-tests.sh
   ```

The script will guide you through each test step and wait for you to observe the informer output.

### Option 2: Manual Testing

1. **Start the informer** (Terminal 1):
   ```bash
   cd /Users/vsatyanaraya/src/github.com/snapshot-informer
   go run main.go
   ```

2. **Create PVCs** (Terminal 2):
   ```bash
   kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig \
     apply -f tests/01-pvcs.yaml
   
   # Wait for PVCs to be bound
   kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig \
     get pvc -n snapshots -w
   ```

3. **Test ADD events**:
   ```bash
   # Create initial snapshots
   kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig \
     apply -f tests/02-snapshots-initial.yaml
   
   # Watch the informer output in Terminal 1 for ADD events
   ```

4. **Test more ADD events**:
   ```bash
   # Create batch snapshots
   kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig \
     apply -f tests/03-snapshots-batch.yaml
   ```

5. **Test UPDATE events**:
   ```bash
   # Update snapshots with new labels/annotations
   kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig \
     apply -f tests/04-snapshots-update.yaml
   
   # Or manually patch a snapshot
   kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig \
     annotate volumesnapshot snapshot-1 -n snapshots test-update="manual-update"
   ```

6. **Test DELETE events**:
   ```bash
   # Delete a single snapshot
   kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig \
     delete volumesnapshot snapshot-1 -n snapshots
   
   # Delete multiple snapshots
   kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig \
     delete volumesnapshot snapshot-2 snapshot-3 -n snapshots
   
   # Delete all test snapshots
   kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig \
     delete volumesnapshot -n snapshots -l app=snapshot-test
   ```

## Expected Informer Output

### ADD Event
```
=== VolumeSnapshot ADDED ===
Name: snapshots/snapshot-1
Status: Not available yet
```

After a few moments, you should see UPDATE events as the snapshot is being created:
```
=== VolumeSnapshot UPDATED ===
Name: snapshots/snapshot-1
ResourceVersion: 12345 -> 12346
ReadyToUse: false
BoundContent: snapcontent-xxxxx
```

When the snapshot becomes ready:
```
=== VolumeSnapshot UPDATED ===
Name: snapshots/snapshot-1
ResourceVersion: 12346 -> 12347
ReadyToUse: true
BoundContent: snapcontent-xxxxx
RestoreSize: 1Gi
CreationTime: 2024-01-01T00:00:00Z
🎉 Snapshot became READY!
```

### UPDATE Event
```
=== VolumeSnapshot UPDATED ===
Name: snapshots/snapshot-1
ResourceVersion: 12347 -> 12348
ReadyToUse: true
BoundContent: snapcontent-xxxxx
RestoreSize: 1Gi
CreationTime: 2024-01-01T00:00:00Z
```

### DELETE Event
```
=== VolumeSnapshot DELETED ===
Name: snapshots/snapshot-1
```

## Verification Commands

### List all test PVCs
```bash
kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig \
  get pvc -n snapshots -l app=snapshot-test
```

### List all test snapshots
```bash
kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig \
  get volumesnapshot -n snapshots -l app=snapshot-test
```

### Watch snapshots in real-time
```bash
kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig \
  get volumesnapshot -n snapshots -w
```

### Get detailed snapshot information
```bash
kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig \
  describe volumesnapshot snapshot-1 -n snapshots
```

### Check snapshot status
```bash
kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig \
  get volumesnapshot -n snapshots -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.status.readyToUse}{"\n"}{end}'
```

## Cleanup

### Clean up all test resources
```bash
# Delete snapshots
kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig \
  delete volumesnapshot -n snapshots -l app=snapshot-test

# Delete PVCs
kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig \
  delete pvc -n snapshots -l app=snapshot-test
```

## Troubleshooting

### Informer not receiving events
1. Check if the informer is running and connected to the cluster
2. Verify the kubeconfig path is correct
3. Ensure you have permissions to watch VolumeSnapshot resources

### PVCs stuck in Pending
1. Check if the storage class exists and is available
2. Verify there's enough storage capacity
3. Check the storage provisioner logs

### Snapshots stuck in Pending
1. Verify the VolumeSnapshotClass exists
2. Check if the CSI driver supports snapshots
3. Ensure the source PVC is bound
4. Check the snapshot controller logs

### No UPDATE events when snapshot becomes ready
This is normal! The informer will show UPDATE events as the snapshot status changes. If you don't see the "🎉 Snapshot became READY!" message, the snapshot might already be ready when the informer started.

## Test Scenarios Covered

- ✅ **ADD events**: Creating new snapshots
- ✅ **UPDATE events**: Modifying snapshot metadata (labels, annotations)
- ✅ **UPDATE events**: Snapshot status changes (Pending → Ready)
- ✅ **DELETE events**: Removing snapshots
- ✅ **Batch operations**: Multiple snapshots created/deleted at once
- ✅ **Status tracking**: Monitoring ReadyToUse, RestoreSize, CreationTime
- ✅ **Error detection**: Capturing snapshot errors (if any occur)

## Next Steps

After verifying the informer works correctly:
1. Containerize the application (see main project README)
2. Deploy to the Kubernetes cluster
3. Test in-cluster monitoring
4. Add metrics and alerting
5. Implement custom business logic based on snapshot events

