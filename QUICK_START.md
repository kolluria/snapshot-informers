# Quick Start: Creating a Snapshot Informer

## TL;DR - The 6 Steps

```go
// 1. Create REST config
config, err := clientcmd.BuildConfigFromFlags("", kubeconfigPath)

// 2. Create snapshot client
snapshotClient, err := versioned.NewForConfig(config)

// 3. Create informer factory
informerFactory := snapshotinformers.NewSharedInformerFactoryWithOptions(
    snapshotClient,
    0, // resync period
    snapshotinformers.WithNamespace("your-namespace"),
)

// 4. Get the informer
snapshotInformer := informerFactory.Snapshot().V1().VolumeSnapshots().Informer()

// 5. Add event handlers
snapshotInformer.AddEventHandler(cache.ResourceEventHandlerFuncs{
    AddFunc:    func(obj interface{}) { /* handle add */ },
    UpdateFunc: func(oldObj, newObj interface{}) { /* handle update */ },
    DeleteFunc: func(obj interface{}) { /* handle delete */ },
})

// 6. Start and sync
stopCh := make(chan struct{})
informerFactory.Start(stopCh)
cache.WaitForCacheSync(stopCh, snapshotInformer.HasSynced)
<-stopCh // keep running
```

## Required Imports

```go
import (
    snapshotv1 "github.com/kubernetes-csi/external-snapshotter/client/v8/apis/volumesnapshot/v1"
    "github.com/kubernetes-csi/external-snapshotter/client/v8/clientset/versioned"
    snapshotinformers "github.com/kubernetes-csi/external-snapshotter/client/v8/informers/externalversions"
    "k8s.io/client-go/tools/cache"
    "k8s.io/client-go/tools/clientcmd"
)
```

## Key Concepts

### Informer Factory
The factory is the entry point for creating informers:
- `NewSharedInformerFactory()` - watches all namespaces
- `NewSharedInformerFactoryWithOptions()` - with options like namespace filtering

### Available Informers
```go
// VolumeSnapshot - user-created snapshots
informerFactory.Snapshot().V1().VolumeSnapshots()

// VolumeSnapshotContent - actual snapshot backing storage
informerFactory.Snapshot().V1().VolumeSnapshotContents()

// VolumeSnapshotClass - snapshot class definitions
informerFactory.Snapshot().V1().VolumeSnapshotClasses()
```

### Event Handlers
Three types of events:
- **AddFunc**: Called when a new resource is created
- **UpdateFunc**: Called when a resource is modified
- **DeleteFunc**: Called when a resource is deleted

### Cache Sync
Always wait for cache sync before using the informer:
```go
if !cache.WaitForCacheSync(stopCh, informer.HasSynced) {
    // handle error
}
```

## Accessing Snapshot Data

### From Event Handlers
```go
AddFunc: func(obj interface{}) {
    snapshot := obj.(*snapshotv1.VolumeSnapshot)
    // Access snapshot fields
    name := snapshot.Name
    namespace := snapshot.Namespace
    ready := snapshot.Status.ReadyToUse
}
```

### From Listers (Cache)
```go
lister := informerFactory.Snapshot().V1().VolumeSnapshots().Lister()

// Get one snapshot
snapshot, err := lister.VolumeSnapshots("namespace").Get("snapshot-name")

// List all in namespace
snapshots, err := lister.VolumeSnapshots("namespace").List(labels.Everything())
```

## Important Snapshot Fields

```go
// Metadata
snapshot.Name
snapshot.Namespace
snapshot.CreationTimestamp
snapshot.Annotations
snapshot.Labels

// Spec
snapshot.Spec.Source.PersistentVolumeClaimName  // Source PVC
snapshot.Spec.VolumeSnapshotClassName           // Snapshot class

// Status
snapshot.Status.ReadyToUse                      // *bool - is snapshot ready?
snapshot.Status.RestoreSize                     // *resource.Quantity - snapshot size
snapshot.Status.BoundVolumeSnapshotContentName  // *string - bound content
snapshot.Status.CreationTime                    // *metav1.Time - when created
snapshot.Status.Error                           // *VolumeSnapshotError - error if any
```

## Common Patterns

### Detect Ready State
```go
UpdateFunc: func(oldObj, newObj interface{}) {
    oldSnap := oldObj.(*snapshotv1.VolumeSnapshot)
    newSnap := newObj.(*snapshotv1.VolumeSnapshot)
    
    oldReady := oldSnap.Status != nil && 
                oldSnap.Status.ReadyToUse != nil && 
                *oldSnap.Status.ReadyToUse
    newReady := newSnap.Status != nil && 
                newSnap.Status.ReadyToUse != nil && 
                *newSnap.Status.ReadyToUse
    
    if !oldReady && newReady {
        fmt.Println("Snapshot became ready!")
    }
}
```

### Filter by Label
```go
UpdateFunc: func(oldObj, newObj interface{}) {
    snapshot := newObj.(*snapshotv1.VolumeSnapshot)
    
    if snapshot.Labels["app"] == "myapp" {
        // Handle only snapshots with this label
    }
}
```

### Graceful Shutdown
```go
stopCh := make(chan struct{})
defer close(stopCh)

// Handle signals
sigCh := make(chan os.Signal, 1)
signal.Notify(sigCh, syscall.SIGINT, syscall.SIGTERM)

go func() {
    <-sigCh
    close(stopCh)
}()

informerFactory.Start(stopCh)
<-stopCh
```

## Testing Locally

```bash
# Build
go build -o snapshot-informer main.go

# Run
./snapshot-informer

# In another terminal, create a snapshot
kubectl create -f test-snapshot.yaml -n snapshots

# Watch the informer output
```

## Next: Containerization

See `Dockerfile` and deployment manifests for running in-cluster.

