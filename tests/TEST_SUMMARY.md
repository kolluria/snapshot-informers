# Test Manifests Summary

## Overview
This test suite verifies the snapshot informer's ability to detect and react to VolumeSnapshot lifecycle events.

## Configuration
- **Cluster**: 10.162.75.154
- **Kubeconfig**: `/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig`
- **Namespace**: `snapshots`
- **Storage Class**: `wcpglobal-storage-profile`
- **VolumeSnapshotClass**: `volumesnapshotclass-delete`

## Test Files Created

### Manifests
1. **01-pvcs.yaml** - 5 test PVCs (1Gi, 2Gi, 5Gi, 1Gi, 1Gi)
2. **02-snapshots-initial.yaml** - 3 initial snapshots for ADD event testing
3. **03-snapshots-batch.yaml** - 2 batch snapshots for multiple ADD events
4. **04-snapshots-update.yaml** - Updated snapshots for UPDATE event testing

### Scripts
1. **run-tests.sh** - Comprehensive automated test suite
2. **quick-test.sh** - Fast single snapshot lifecycle test

### Documentation
1. **README.md** - Complete testing guide with manual and automated options
2. **TEST_SUMMARY.md** - This file

## Quick Start

### Terminal 1: Start the Informer
```bash
cd /Users/vsatyanaraya/src/github.com/snapshot-informer
go run main.go
```

### Terminal 2: Run Tests

**Option A - Quick Test (1 minute)**
```bash
cd /Users/vsatyanaraya/src/github.com/snapshot-informer/tests
./quick-test.sh
```

**Option B - Full Test Suite (5-10 minutes)**
```bash
cd /Users/vsatyanaraya/src/github.com/snapshot-informer/tests
./run-tests.sh
```

## What Gets Tested

| Test | Event Type | Description |
|------|-----------|-------------|
| Create PVCs | - | Setup: Create 5 PVCs for snapshot sources |
| Create initial snapshots | ADD | 3 snapshots created individually |
| Create batch snapshots | ADD | 2 snapshots created together |
| Update snapshots | UPDATE | Modify labels and annotations |
| Patch snapshot | UPDATE | Add annotation via kubectl patch |
| Delete single snapshot | DELETE | Remove one snapshot |
| Delete multiple snapshots | DELETE | Remove 2 snapshots at once |
| Cleanup all | DELETE | Remove all remaining snapshots |

## Expected Events

### 1. ADD Events
- Informer detects new snapshot creation
- Shows initial status (usually "Not available yet")
- May show subsequent UPDATE events as snapshot is processed

### 2. UPDATE Events
- Metadata changes (labels, annotations)
- Status changes (ReadyToUse: false → true)
- Special detection when snapshot becomes ready (🎉 emoji)

### 3. DELETE Events
- Informer detects snapshot removal
- Shows namespace and name of deleted snapshot

## Verification Checklist

After running tests, verify:
- [ ] ADD events detected for all new snapshots
- [ ] UPDATE events detected when snapshots become ready
- [ ] UPDATE events detected when metadata changes
- [ ] DELETE events detected for removed snapshots
- [ ] Snapshot status information displayed correctly
- [ ] No errors in informer output
- [ ] All snapshots eventually reach ReadyToUse: true

## Example Output

```
Starting VolumeSnapshot informer...
Waiting for informer cache to sync...
Informer cache synced successfully. Watching for VolumeSnapshot changes...

=== VolumeSnapshot ADDED ===
Name: snapshots/snapshot-1
Status: Not available yet

=== VolumeSnapshot UPDATED ===
Name: snapshots/snapshot-1
ResourceVersion: 12345 -> 12346
ReadyToUse: false
BoundContent: snapcontent-abc123

=== VolumeSnapshot UPDATED ===
Name: snapshots/snapshot-1
ResourceVersion: 12346 -> 12347
ReadyToUse: true
BoundContent: snapcontent-abc123
RestoreSize: 1Gi
CreationTime: 2024-11-21T10:30:00Z
🎉 Snapshot became READY!

=== VolumeSnapshot UPDATED ===
Name: snapshots/snapshot-1
ResourceVersion: 12347 -> 12348
ReadyToUse: true
BoundContent: snapcontent-abc123
RestoreSize: 1Gi
CreationTime: 2024-11-21T10:30:00Z

=== VolumeSnapshot DELETED ===
Name: snapshots/snapshot-1
```

## Troubleshooting

### No events appearing
- Ensure informer is running and connected
- Check namespace is correct (`snapshots`)
- Verify kubeconfig path

### Snapshots stuck in Pending
- Check VolumeSnapshotClass exists
- Verify CSI driver supports snapshots
- Ensure source PVC is bound

### UPDATE events but no "became READY"
- Snapshot may have been ready before informer started
- This is normal if informer starts after snapshot creation

## Cleanup

```bash
# Remove all test resources
kubectl --kubeconfig=/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig \
  delete volumesnapshot,pvc -n snapshots -l app=snapshot-test
```

## Next Steps
1. ✅ Verify informer detects all event types
2. ⏳ Containerize the application
3. ⏳ Deploy to Kubernetes cluster
4. ⏳ Test in-cluster operation

