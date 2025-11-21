# Snapshot Informer Implementation Plan

## Overview
This document explains how to use the Kubernetes CSI External Snapshotter client library to monitor VolumeSnapshot resources in real-time using informers.

## What is an Informer?

An **informer** is a Kubernetes client-go pattern that:
- Watches Kubernetes resources for changes (Add/Update/Delete events)
- Maintains a local cache of resources for efficient access
- Provides event handlers to react to resource changes
- Automatically handles reconnection and resynchronization

## Package Structure

The external-snapshotter client library provides several key packages:

```
github.com/kubernetes-csi/external-snapshotter/client/v8/
├── apis/volumesnapshot/v1              # API types (VolumeSnapshot, VolumeSnapshotContent, etc.)
├── clientset/versioned                 # Typed client for snapshot resources
├── informers/externalversions          # Informer factory
│   └── volumesnapshot/v1              # VolumeSnapshot informers
└── listers/volumesnapshot/v1          # Listers for cached data
```

## How to Create an Informer

### Step 1: Create a REST Config
First, create a Kubernetes REST config from your kubeconfig file:

```go
import "k8s.io/client-go/tools/clientcmd"

config, err := clientcmd.BuildConfigFromFlags("", kubeconfigPath)
if err != nil {
    // handle error
}
```

### Step 2: Create a Snapshot Client
Create a versioned clientset for snapshot resources:

```go
import "github.com/kubernetes-csi/external-snapshotter/client/v8/clientset/versioned"

snapshotClient, err := versioned.NewForConfig(config)
if err != nil {
    // handle error
}
```

### Step 3: Create a Shared Informer Factory
The factory manages informers for all snapshot resource types:

```go
import snapshotinformers "github.com/kubernetes-csi/external-snapshotter/client/v8/informers/externalversions"

// Option 1: Watch all namespaces
informerFactory := snapshotinformers.NewSharedInformerFactory(
    snapshotClient,
    time.Minute * 5, // resync period (0 for no periodic resync)
)

// Option 2: Watch a specific namespace
informerFactory := snapshotinformers.NewSharedInformerFactoryWithOptions(
    snapshotClient,
    0, // resync period
    snapshotinformers.WithNamespace("snapshots"),
)
```

### Step 4: Get the Specific Resource Informer
Access the VolumeSnapshot informer from the factory:

```go
// Get the VolumeSnapshot informer
snapshotInformer := informerFactory.Snapshot().V1().VolumeSnapshots().Informer()
```

### Step 5: Add Event Handlers
Register callbacks for Add, Update, and Delete events:

```go
import (
    snapshotv1 "github.com/kubernetes-csi/external-snapshotter/client/v8/apis/volumesnapshot/v1"
    "k8s.io/client-go/tools/cache"
)

snapshotInformer.AddEventHandler(cache.ResourceEventHandlerFuncs{
    AddFunc: func(obj interface{}) {
        snapshot := obj.(*snapshotv1.VolumeSnapshot)
        fmt.Printf("Snapshot ADDED: %s/%s\n", snapshot.Namespace, snapshot.Name)
        // Handle new snapshot
    },
    UpdateFunc: func(oldObj, newObj interface{}) {
        oldSnapshot := oldObj.(*snapshotv1.VolumeSnapshot)
        newSnapshot := newObj.(*snapshotv1.VolumeSnapshot)
        fmt.Printf("Snapshot UPDATED: %s/%s\n", newSnapshot.Namespace, newSnapshot.Name)
        // Handle snapshot update
    },
    DeleteFunc: func(obj interface{}) {
        snapshot := obj.(*snapshotv1.VolumeSnapshot)
        fmt.Printf("Snapshot DELETED: %s/%s\n", snapshot.Namespace, snapshot.Name)
        // Handle snapshot deletion
    },
})
```

### Step 6: Start the Informer
Start the informer and wait for cache synchronization:

```go
// Create a stop channel to control the informer lifecycle
stopCh := make(chan struct{})
defer close(stopCh)

// Start the informer
informerFactory.Start(stopCh)

// Wait for the cache to sync
if !cache.WaitForCacheSync(stopCh, snapshotInformer.HasSynced) {
    // handle sync error
}

// Keep the program running
<-stopCh
```

## Available Snapshot Resources

The informer factory provides access to three main snapshot resources:

### 1. VolumeSnapshot
Individual snapshot instances created by users:
```go
snapshotInformer := informerFactory.Snapshot().V1().VolumeSnapshots()
```

### 2. VolumeSnapshotContent
The actual snapshot content (similar to PV for PVC):
```go
contentInformer := informerFactory.Snapshot().V1().VolumeSnapshotContents()
```

### 3. VolumeSnapshotClass
Snapshot class definitions (similar to StorageClass):
```go
classInformer := informerFactory.Snapshot().V1().VolumeSnapshotClasses()
```

## Accessing Snapshot Data

### Using the Informer Cache
Once synced, you can query the cache without hitting the API server:

```go
// Get the lister
snapshotLister := informerFactory.Snapshot().V1().VolumeSnapshots().Lister()

// List all snapshots in a namespace
snapshots, err := snapshotLister.VolumeSnapshots("snapshots").List(labels.Everything())

// Get a specific snapshot
snapshot, err := snapshotLister.VolumeSnapshots("snapshots").Get("my-snapshot")
```

### Accessing Snapshot Status
The VolumeSnapshot object contains useful status information:

```go
func handleSnapshotUpdate(snapshot *snapshotv1.VolumeSnapshot) {
    if snapshot.Status != nil {
        // Check if snapshot is ready
        if snapshot.Status.ReadyToUse != nil && *snapshot.Status.ReadyToUse {
            fmt.Printf("Snapshot %s is ready to use\n", snapshot.Name)
        }
        
        // Get snapshot size
        if snapshot.Status.RestoreSize != nil {
            fmt.Printf("Snapshot size: %s\n", snapshot.Status.RestoreSize.String())
        }
        
        // Get bound content name
        if snapshot.Status.BoundVolumeSnapshotContentName != nil {
            fmt.Printf("Bound to content: %s\n", *snapshot.Status.BoundVolumeSnapshotContentName)
        }
        
        // Check for errors
        if snapshot.Status.Error != nil {
            fmt.Printf("Snapshot error: %s\n", *snapshot.Status.Error.Message)
        }
    }
}
```

## Use Cases for Snapshot Monitoring

1. **Backup Monitoring**: Track when snapshots are created and become ready
2. **Lifecycle Management**: Detect and clean up old snapshots
3. **Error Detection**: Monitor for snapshot creation failures
4. **Metrics Collection**: Gather statistics on snapshot sizes and creation times
5. **Compliance**: Ensure snapshots are created according to policy
6. **Alerting**: Trigger notifications when snapshots fail or take too long

## Best Practices

1. **Use Namespace Filtering**: If you only need to watch specific namespaces, use `WithNamespace()` option
2. **Set Appropriate Resync Period**: Use 0 for no periodic resync, or a longer period (5-10 minutes) to avoid unnecessary API calls
3. **Handle Errors Gracefully**: Always check snapshot status for errors
4. **Use Listers for Queries**: Access the cache via listers instead of making API calls
5. **Implement Proper Shutdown**: Use context or stop channels to cleanly shut down informers
6. **Add Logging**: Log important events for debugging and auditing

## Next Steps

1. ✅ Implement basic VolumeSnapshot informer
2. ⏳ Add VolumeSnapshotContent monitoring
3. ⏳ Implement detailed status tracking
4. ⏳ Add metrics collection
5. ⏳ Containerize the application
6. ⏳ Deploy to Kubernetes cluster
7. ⏳ Test with real snapshots in the `snapshots` namespace

## Testing Plan

1. Deploy the informer to the cluster
2. Create test VolumeSnapshots in the `snapshots` namespace
3. Verify Add events are detected
4. Update snapshot annotations and verify Update events
5. Delete snapshots and verify Delete events
6. Monitor snapshot status transitions (Pending → Ready)
7. Test error scenarios (invalid snapshot class, etc.)

