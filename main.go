package main

import (
	"fmt"

	snapshotv1 "github.com/kubernetes-csi/external-snapshotter/client/v8/apis/volumesnapshot/v1"
	"github.com/kubernetes-csi/external-snapshotter/client/v8/clientset/versioned"
	snapshotinformers "github.com/kubernetes-csi/external-snapshotter/client/v8/informers/externalversions"
	"k8s.io/client-go/tools/cache"
	"k8s.io/client-go/tools/clientcmd"
)

func main() {
	kubeconfig := "/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig"

	config, err := clientcmd.BuildConfigFromFlags("", kubeconfig)
	if err != nil {
		fmt.Printf("Error building kubeconfig: %v\n", err)
		return
	}

	fmt.Println("Successfully created REST client config for the cluster")
	fmt.Printf("Host: %s\n", config.Host)

	// Create a snapshot client
	snapshotClient, err := versioned.NewForConfig(config)
	if err != nil {
		fmt.Printf("Error creating snapshot client: %v\n", err)
		return
	}

	// Create a shared informer factory for the snapshots namespace
	informerFactory := snapshotinformers.NewSharedInformerFactoryWithOptions(
		snapshotClient,
		0, // resync period (0 means no periodic resync)
		snapshotinformers.WithNamespace("snapshots"),
	)

	// Get the VolumeSnapshot informer
	snapshotInformer := informerFactory.Snapshot().V1().VolumeSnapshots().Informer()

	// Add event handlers to react to snapshot changes
	snapshotInformer.AddEventHandler(cache.ResourceEventHandlerFuncs{
		AddFunc: func(obj interface{}) {
			snapshot := obj.(*snapshotv1.VolumeSnapshot)
			fmt.Printf("\n=== VolumeSnapshot ADDED ===\n")
			fmt.Printf("Name: %s/%s\n", snapshot.Namespace, snapshot.Name)
			printSnapshotStatus(snapshot)
		},
		UpdateFunc: func(oldObj, newObj any) {
			oldSnapshot := oldObj.(*snapshotv1.VolumeSnapshot)
			newSnapshot := newObj.(*snapshotv1.VolumeSnapshot)
			fmt.Printf("\n=== VolumeSnapshot UPDATED ===\n")
			fmt.Printf("Name: %s/%s\n", newSnapshot.Namespace, newSnapshot.Name)
			fmt.Printf("ResourceVersion: %s -> %s\n", oldSnapshot.ResourceVersion, newSnapshot.ResourceVersion)
			printSnapshotStatus(newSnapshot)

			// Detect status changes
			oldReady := oldSnapshot.Status != nil && oldSnapshot.Status.ReadyToUse != nil && *oldSnapshot.Status.ReadyToUse
			newReady := newSnapshot.Status != nil && newSnapshot.Status.ReadyToUse != nil && *newSnapshot.Status.ReadyToUse
			if !oldReady && newReady {
				fmt.Printf("🎉 Snapshot became READY!\n")
			}
		},
		DeleteFunc: func(obj interface{}) {
			snapshot := obj.(*snapshotv1.VolumeSnapshot)
			fmt.Printf("\n=== VolumeSnapshot DELETED ===\n")
			fmt.Printf("Name: %s/%s\n", snapshot.Namespace, snapshot.Name)
		},
	})

	// Create a stop channel
	stopCh := make(chan struct{})
	defer close(stopCh)

	// Start the informer
	fmt.Println("Starting VolumeSnapshot informer...")
	informerFactory.Start(stopCh)

	// Wait for the cache to sync
	fmt.Println("Waiting for informer cache to sync...")
	if !cache.WaitForCacheSync(stopCh, snapshotInformer.HasSynced) {
		fmt.Println("Error syncing cache")
		return
	}

	fmt.Println("Informer cache synced successfully. Watching for VolumeSnapshot changes...")

	// Keep the program running
	<-stopCh
}

// printSnapshotStatus prints detailed status information about a VolumeSnapshot
func printSnapshotStatus(snapshot *snapshotv1.VolumeSnapshot) {
	if snapshot.Status == nil {
		fmt.Printf("Status: Not available yet\n")
		return
	}

	// Ready status
	if snapshot.Status.ReadyToUse != nil {
		fmt.Printf("ReadyToUse: %v\n", *snapshot.Status.ReadyToUse)
	} else {
		fmt.Printf("ReadyToUse: unknown\n")
	}

	// Bound content
	if snapshot.Status.BoundVolumeSnapshotContentName != nil {
		fmt.Printf("BoundContent: %s\n", *snapshot.Status.BoundVolumeSnapshotContentName)
	}

	// Snapshot size
	if snapshot.Status.RestoreSize != nil {
		fmt.Printf("RestoreSize: %s\n", snapshot.Status.RestoreSize.String())
	}

	// Creation time
	if snapshot.Status.CreationTime != nil {
		fmt.Printf("CreationTime: %s\n", snapshot.Status.CreationTime.String())
	}

	// Error status
	if snapshot.Status.Error != nil {
		fmt.Printf("❌ Error: %s (Time: %s)\n", *snapshot.Status.Error.Message, snapshot.Status.Error.Time.String())
	}
}
