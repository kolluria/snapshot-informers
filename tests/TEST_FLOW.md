# Test Flow Diagram

## Test Execution Flow

```
┌─────────────────────────────────────────────────────────────────┐
│                    Test Preparation                              │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
                    ┌──────────────────┐
                    │ Start Informer   │
                    │  (Terminal 1)    │
                    └──────────────────┘
                              │
                              ▼
                    ┌──────────────────┐
                    │ Run Test Script  │
                    │  (Terminal 2)    │
                    └──────────────────┘
                              │
┌─────────────────────────────┴─────────────────────────────┐
│                                                             │
▼                                                             ▼

┌──────────────────────────────────────┐    ┌──────────────────────────────────────┐
│         Automated Test               │    │         Manual Test                  │
│      (run-tests.sh)                  │    │      (kubectl commands)              │
└──────────────────────────────────────┘    └──────────────────────────────────────┘
                │                                            │
                ▼                                            ▼
┌─────────────────────────────────────────────────────────────────┐
│                      Test Sequence                               │
└─────────────────────────────────────────────────────────────────┘

Step 1: Setup
─────────────
┌──────────────────┐
│  Create 5 PVCs   │
│  (01-pvcs.yaml)  │
└────────┬─────────┘
         │
         ▼
   Wait for Bound
         │
         ▼

Step 2: Test ADD Events
────────────────────────
┌──────────────────────────┐
│ Create 3 snapshots       │
│ (02-snapshots-initial)   │
└────────┬─────────────────┘
         │
         ▼
    Informer Output:
    ┌─────────────────────────┐
    │ === ADDED ===           │
    │ snapshot-1              │
    │ === ADDED ===           │
    │ snapshot-2              │
    │ === ADDED ===           │
    │ snapshot-3              │
    └─────────────────────────┘
         │
         ▼
    Watch for UPDATE events as snapshots become ready
    ┌─────────────────────────┐
    │ === UPDATED ===         │
    │ snapshot-1              │
    │ ReadyToUse: false       │
    │ === UPDATED ===         │
    │ snapshot-1              │
    │ ReadyToUse: true        │
    │ 🎉 Snapshot became READY!│
    └─────────────────────────┘
         │
         ▼

Step 3: Test Batch ADD Events
──────────────────────────────
┌──────────────────────────┐
│ Create 2 more snapshots  │
│ (03-snapshots-batch)     │
└────────┬─────────────────┘
         │
         ▼
    Informer Output:
    ┌─────────────────────────┐
    │ === ADDED ===           │
    │ snapshot-batch-1        │
    │ === ADDED ===           │
    │ snapshot-batch-2        │
    └─────────────────────────┘
         │
         ▼

Step 4: Test UPDATE Events (Metadata)
──────────────────────────────────────
┌──────────────────────────┐
│ Update labels/annotations│
│ (04-snapshots-update)    │
└────────┬─────────────────┘
         │
         ▼
    Informer Output:
    ┌─────────────────────────┐
    │ === UPDATED ===         │
    │ snapshot-1              │
    │ (labels changed)        │
    │ === UPDATED ===         │
    │ snapshot-2              │
    │ (annotations changed)   │
    └─────────────────────────┘
         │
         ▼

Step 5: Test UPDATE Events (Patch)
───────────────────────────────────
┌──────────────────────────┐
│ Patch annotation         │
│ (kubectl annotate)       │
└────────┬─────────────────┘
         │
         ▼
    Informer Output:
    ┌─────────────────────────┐
    │ === UPDATED ===         │
    │ snapshot-3              │
    │ (annotation patched)    │
    └─────────────────────────┘
         │
         ▼

Step 6: Test DELETE Event (Single)
───────────────────────────────────
┌──────────────────────────┐
│ Delete 1 snapshot        │
│ (kubectl delete)         │
└────────┬─────────────────┘
         │
         ▼
    Informer Output:
    ┌─────────────────────────┐
    │ === DELETED ===         │
    │ snapshot-batch-1        │
    └─────────────────────────┘
         │
         ▼

Step 7: Test DELETE Events (Multiple)
──────────────────────────────────────
┌──────────────────────────┐
│ Delete 2 snapshots       │
│ (kubectl delete)         │
└────────┬─────────────────┘
         │
         ▼
    Informer Output:
    ┌─────────────────────────┐
    │ === DELETED ===         │
    │ snapshot-1              │
    │ === DELETED ===         │
    │ snapshot-2              │
    └─────────────────────────┘
         │
         ▼

Step 8: Cleanup
───────────────
┌──────────────────────────┐
│ Delete remaining         │
│ snapshots and PVCs       │
└────────┬─────────────────┘
         │
         ▼
    Informer Output:
    ┌─────────────────────────┐
    │ === DELETED ===         │
    │ snapshot-3              │
    │ === DELETED ===         │
    │ snapshot-batch-2        │
    └─────────────────────────┘
         │
         ▼
┌─────────────────────────────────────────────────────────────────┐
│                    Test Complete ✅                              │
└─────────────────────────────────────────────────────────────────┘
```

## Quick Test Flow (quick-test.sh)

```
Start
  │
  ▼
Create 1 PVC (quick-test-pvc)
  │
  ▼
Wait for Bound
  │
  ▼
Create 1 Snapshot (quick-test-snapshot)
  │                    ┌─────────────────┐
  ├──────────────────> │ ADD Event       │
  │                    └─────────────────┘
  ▼
Wait 10s (for ready)
  │                    ┌─────────────────┐
  ├──────────────────> │ UPDATE Events   │
  │                    │ (status changes)│
  │                    └─────────────────┘
  ▼
Update Annotation
  │                    ┌─────────────────┐
  ├──────────────────> │ UPDATE Event    │
  │                    │ (metadata)      │
  │                    └─────────────────┘
  ▼
Wait 5s
  │
  ▼
Delete Snapshot
  │                    ┌─────────────────┐
  ├──────────────────> │ DELETE Event    │
  │                    └─────────────────┘
  ▼
Delete PVC
  │
  ▼
Complete ✅
```

## Informer State During Tests

```
┌──────────────────────────────────────────────────────────────┐
│                    Informer Lifecycle                         │
└──────────────────────────────────────────────────────────────┘

Application Start
       │
       ▼
┌─────────────────┐
│ Load Kubeconfig │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ Create Client   │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ Create Factory  │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ Get Informer    │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ Add Handlers    │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ Start Informer  │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ Initial Sync    │ ← Lists all existing snapshots
│ (LIST API)      │   Calls AddFunc for each
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ Cache Synced ✓  │
└────────┬────────┘
         │
         ▼
┌─────────────────────────────────────────┐
│         Watching for Changes            │
│         (WATCH API)                     │
│                                         │
│  ┌──────────┐  ┌──────────┐  ┌──────┐ │
│  │   ADD    │  │  UPDATE  │  │DELETE│ │
│  │  Events  │  │  Events  │  │Events│ │
│  └──────────┘  └──────────┘  └──────┘ │
│                                         │
│  Runs continuously until stopped        │
└─────────────────────────────────────────┘
         │
         ▼
   Ctrl+C or Stop Signal
         │
         ▼
┌─────────────────┐
│ Shutdown        │
└─────────────────┘
```

## Event Handler Flow

```
Kubernetes API Server detects change
         │
         ▼
Watch connection sends event
         │
         ▼
Informer receives event
         │
    ┌────┴────┬────────┬────────┐
    │         │        │        │
    ▼         ▼        ▼        ▼
  ADD      UPDATE   DELETE   ERROR
  Event    Event    Event    (retry)
    │         │        │
    ▼         ▼        ▼
Update    Update   Remove
Cache     Cache    from Cache
    │         │        │
    ▼         ▼        ▼
Call      Call     Call
AddFunc   UpdateFunc DeleteFunc
    │         │        │
    ▼         ▼        ▼
Your custom business logic
    │         │        │
    ▼         ▼        ▼
  Print    Print    Print
  Status   Status   Status
```

## Resource Relationships

```
┌─────────────────────────────────────────────────────────────┐
│                    Test Resources                            │
└─────────────────────────────────────────────────────────────┘

StorageClass: wcpglobal-storage-profile
         │
         │ (used by)
         ▼
┌─────────────────┐
│  PersistentVolume│
│  Claims (PVCs)  │
│                 │
│  • test-pvc-1   │
│  • test-pvc-2   │
│  • test-pvc-3   │
│  • test-pvc-4   │
│  • test-pvc-5   │
└────────┬────────┘
         │
         │ (source for)
         ▼
┌─────────────────┐
│ VolumeSnapshots │
│                 │
│  • snapshot-1   │──┐
│  • snapshot-2   │  │
│  • snapshot-3   │  │ (uses)
│  • snapshot-    │  │
│    batch-1      │  │
│  • snapshot-    │  │
│    batch-2      │  │
└─────────────────┘  │
                     │
                     ▼
         VolumeSnapshotClass:
         volumesnapshotclass-delete
                     │
                     │ (creates)
                     ▼
         ┌─────────────────────┐
         │VolumeSnapshotContent│
         │  (auto-created)     │
         └─────────────────────┘
```

## Success Criteria

✅ All ADD events detected
✅ All UPDATE events detected (metadata + status)
✅ All DELETE events detected
✅ Snapshot status correctly displayed
✅ Ready state transition detected (🎉)
✅ No errors in informer
✅ Clean startup and shutdown

