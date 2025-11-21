#!/bin/bash

# Cleanup script for test resources

KUBECONFIG="/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig"
NAMESPACE="snapshots"

echo "🧹 Cleaning up snapshot informer test resources..."
echo ""

# Delete snapshots
echo "Deleting VolumeSnapshots..."
kubectl --kubeconfig="$KUBECONFIG" delete volumesnapshot -n "$NAMESPACE" -l app=snapshot-test --ignore-not-found=true
kubectl --kubeconfig="$KUBECONFIG" delete volumesnapshot quick-test-snapshot -n "$NAMESPACE" --ignore-not-found=true

echo "Waiting for snapshots to be deleted..."
sleep 3

# Delete PVCs
echo "Deleting PVCs..."
kubectl --kubeconfig="$KUBECONFIG" delete pvc -n "$NAMESPACE" -l app=snapshot-test --ignore-not-found=true
kubectl --kubeconfig="$KUBECONFIG" delete pvc quick-test-pvc -n "$NAMESPACE" --ignore-not-found=true

echo ""
echo "✅ Cleanup complete!"
echo ""
echo "Remaining resources in namespace '$NAMESPACE':"
kubectl --kubeconfig="$KUBECONFIG" get volumesnapshot,pvc -n "$NAMESPACE"

