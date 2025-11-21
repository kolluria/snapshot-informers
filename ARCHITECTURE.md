# Snapshot Informer Architecture

## High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                     Your Application                             │
│                                                                   │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │              Event Handlers                               │  │
│  │  ┌──────────┐  ┌──────────┐  ┌──────────┐              │  │
│  │  │ AddFunc  │  │UpdateFunc│  │DeleteFunc│              │  │
│  │  └────┬─────┘  └────┬─────┘  └────┬─────┘              │  │
│  │       │             │              │                     │  │
│  └───────┼─────────────┼──────────────┼─────────────────────┘  │
│          │             │              │                         │
│          └─────────────┴──────────────┘                         │
│                        │                                         │
│  ┌─────────────────────▼──────────────────────────────────┐    │
│  │              Shared Informer                            │    │
│  │  ┌──────────────────────────────────────────────────┐  │    │
│  │  │           Local Cache (Indexed)                  │  │    │
│  │  │  - Fast lookups                                  │  │    │
│  │  │  - No API server calls                           │  │    │
│  │  │  - Automatically updated                         │  │    │
│  │  └──────────────────────────────────────────────────┘  │    │
│  │                        ▲                                │    │
│  │                        │ Watch events                   │    │
│  └────────────────────────┼────────────────────────────────┘    │
│                           │                                     │
└───────────────────────────┼─────────────────────────────────────┘
                            │
                            │ HTTPS Watch API
                            │
┌───────────────────────────▼─────────────────────────────────────┐
│                  Kubernetes API Server                           │
│                                                                   │
│  ┌────────────────────────────────────────────────────────────┐ │
│  │                     etcd Storage                            │ │
│  │  - VolumeSnapshot resources                                │ │
│  │  - VolumeSnapshotContent resources                         │ │
│  │  - VolumeSnapshotClass resources                           │ │
│  └────────────────────────────────────────────────────────────┘ │
└───────────────────────────────────────────────────────────────────┘
```

## Component Breakdown

### 1. Kubernetes API Server
- Source of truth for all snapshot resources
- Provides Watch API for real-time updates
- Handles authentication and authorization

### 2. Snapshot Client (versioned.Clientset)
- Type-safe client for snapshot resources
- Handles API communication
- Manages authentication tokens

### 3. Informer Factory (SharedInformerFactory)
- Creates and manages informers
- Coordinates cache synchronization
- Supports namespace filtering

### 4. Shared Informer
- Watches API server for changes
- Maintains local cache of resources
- Distributes events to handlers
- Handles reconnection automatically

### 5. Local Cache
- In-memory store of resources
- Indexed for fast lookups
- Automatically kept in sync
- Reduces API server load

### 6. Event Handlers
- Your custom business logic
- React to Add/Update/Delete events
- Access cached data via Listers

## Data Flow

### Initial Sync (Startup)

```
1. Application starts
   │
   ▼
2. Create REST config from kubeconfig
   │
   ▼
3. Create snapshot client
   │
   ▼
4. Create informer factory
   │
   ▼
5. Register event handlers
   │
   ▼
6. Start informer
   │
   ▼
7. Informer lists all existing resources (LIST API)
   │
   ▼
8. Populate local cache
   │
   ▼
9. Call AddFunc for each existing resource
   │
   ▼
10. Start watching for changes (WATCH API)
    │
    ▼
11. Cache sync complete ✓
```

### Runtime Updates

```
Kubernetes API Server detects change
   │
   ▼
Watch API sends event to informer
   │
   ├─ ADD event
   │  └─> Update cache → Call AddFunc
   │
   ├─ MODIFY event
   │  └─> Update cache → Call UpdateFunc
   │
   └─ DELETE event
      └─> Remove from cache → Call DeleteFunc
```

## Informer Lifecycle

```
┌─────────────────────────────────────────────────────────────┐
│                    Informer States                           │
└─────────────────────────────────────────────────────────────┘

Created
   │
   ▼
Started (informerFactory.Start())
   │
   ▼
Syncing (LIST all resources)
   │
   ▼
Synced (cache.WaitForCacheSync() returns true)
   │
   ▼
Running (watching for changes)
   │
   ├─ Handles Add events
   ├─ Handles Update events
   ├─ Handles Delete events
   │
   ▼
Stopped (stopCh closed)
```

## Cache Architecture

```
┌────────────────────────────────────────────────────────────┐
│                    Informer Cache                           │
│                                                              │
│  ┌──────────────────────────────────────────────────────┐  │
│  │  Index: namespace/name                                │  │
│  │  ┌────────────────────────────────────────────────┐  │  │
│  │  │ "snapshots/snap-1" → VolumeSnapshot object     │  │  │
│  │  │ "snapshots/snap-2" → VolumeSnapshot object     │  │  │
│  │  │ "default/snap-3"   → VolumeSnapshot object     │  │  │
│  │  └────────────────────────────────────────────────┘  │  │
│  └──────────────────────────────────────────────────────┘  │
│                                                              │
│  Accessed via:                                               │
│  - Event handlers (obj parameter)                           │
│  - Listers (lister.Get(), lister.List())                   │
│  - Informer.GetStore()                                      │
└────────────────────────────────────────────────────────────┘
```

## Multi-Resource Monitoring

You can monitor multiple resource types simultaneously:

```
┌──────────────────────────────────────────────────────────┐
│            Shared Informer Factory                        │
│                                                            │
│  ┌──────────────────┐  ┌──────────────────┐             │
│  │   VolumeSnapshot │  │VolumeSnapshotCont│             │
│  │     Informer     │  │   ent Informer   │             │
│  │                  │  │                  │             │
│  │  ┌────────────┐  │  │  ┌────────────┐  │             │
│  │  │   Cache    │  │  │  │   Cache    │  │             │
│  │  └────────────┘  │  │  └────────────┘  │             │
│  │  ┌────────────┐  │  │  ┌────────────┐  │             │
│  │  │  Handlers  │  │  │  │  Handlers  │  │             │
│  │  └────────────┘  │  │  └────────────┘  │             │
│  └──────────────────┘  └──────────────────┘             │
│                                                            │
│  ┌──────────────────┐                                     │
│  │VolumeSnapshotClas│                                     │
│  │   s Informer     │                                     │
│  │                  │                                     │
│  │  ┌────────────┐  │                                     │
│  │  │   Cache    │  │                                     │
│  │  └────────────┘  │                                     │
│  │  ┌────────────┐  │                                     │
│  │  │  Handlers  │  │                                     │
│  │  └────────────┘  │                                     │
│  └──────────────────┘                                     │
└──────────────────────────────────────────────────────────┘
```

## Performance Characteristics

### Benefits
- **Reduced API Load**: Cache serves reads locally
- **Real-time Updates**: Watch API provides instant notifications
- **Efficient**: Single watch connection shared across handlers
- **Resilient**: Automatic reconnection and resync

### Considerations
- **Memory**: Cache stores all resources in memory
- **Startup Time**: Initial LIST can be slow for large clusters
- **Network**: Persistent connection to API server

## Resync Period

```
Resync Period = 0 (No periodic resync)
─────────────────────────────────────────────────────────>
  │           │           │           │
  Watch       Watch       Watch       Watch
  event       event       event       event

Resync Period = 5 minutes
─────────────────────────────────────────────────────────>
  │     │     │     │     │     │     │     │
  Watch Full  Watch Full  Watch Full  Watch Full
  event Sync  event Sync  event Sync  event Sync
        ↓           ↓           ↓           ↓
        UpdateFunc  UpdateFunc  UpdateFunc  UpdateFunc
        called for  called for  called for  called for
        all objects all objects all objects all objects
```

**Recommendation**: Use 0 for most cases to avoid unnecessary UpdateFunc calls.

## Error Handling

```
┌────────────────────────────────────────────────────────┐
│              Informer Error Scenarios                   │
└────────────────────────────────────────────────────────┘

Connection Lost
   │
   ▼
Informer automatically retries with exponential backoff
   │
   ├─ Success → Resume watching
   │
   └─ Failure → Keep retrying
      │
      ▼
      Eventually reconnects and resyncs
```

The informer handles most errors automatically:
- Network interruptions
- API server restarts
- Authentication token refresh

## Best Practices

1. **Single Factory**: Create one SharedInformerFactory per application
2. **Share Informers**: Multiple handlers can use the same informer
3. **Namespace Filtering**: Use `WithNamespace()` to reduce memory
4. **Graceful Shutdown**: Always close stopCh on exit
5. **Cache Sync**: Wait for sync before trusting cache data
6. **Idempotent Handlers**: Handlers may be called multiple times for same event

## Example: Complete Flow

```go
// 1. Setup
config := clientcmd.BuildConfigFromFlags("", kubeconfig)
client := versioned.NewForConfig(config)
factory := snapshotinformers.NewSharedInformerFactory(client, 0)

// 2. Get informer
informer := factory.Snapshot().V1().VolumeSnapshots().Informer()

// 3. Register handlers
informer.AddEventHandler(cache.ResourceEventHandlerFuncs{
    AddFunc: func(obj interface{}) {
        // React to new snapshot
    },
})

// 4. Start
stopCh := make(chan struct{})
factory.Start(stopCh)

// 5. Wait for sync
cache.WaitForCacheSync(stopCh, informer.HasSynced)

// 6. Run
<-stopCh  // Blocks until stopCh is closed
```

This architecture provides a robust, efficient way to monitor Kubernetes snapshot resources in real-time!

