#!/bin/bash

# Quick test script for rapid testing
# This script creates one snapshot, updates it, and deletes it

KUBECONFIG="/Users/vsatyanaraya/kubeconfigs/wcp/9.x/10.162.75.154/sv_kubeconfig"
NAMESPACE="snapshots"

echo "🚀 Quick Snapshot Test"
echo ""

# Create a single PVC
echo "1️⃣  Creating test PVC..."
kubectl --kubeconfig="$KUBECONFIG" apply -f - <<EOF
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: quick-test-pvc
  namespace: $NAMESPACE
spec:
  accessModes:
    - ReadWriteOnce
  storageClassName: wcpglobal-storage-profile
  resources:
    requests:
      storage: 1Gi
EOF

echo "   Waiting for PVC to be bound..."
kubectl --kubeconfig="$KUBECONFIG" wait --for=jsonpath='{.status.phase}'=Bound \
  pvc/quick-test-pvc -n "$NAMESPACE" --timeout=60s || true

echo ""
echo "2️⃣  Creating snapshot (watch for ADD event)..."
sleep 2
kubectl --kubeconfig="$KUBECONFIG" apply -f - <<EOF
apiVersion: snapshot.storage.k8s.io/v1
kind: VolumeSnapshot
metadata:
  name: quick-test-snapshot
  namespace: $NAMESPACE
  labels:
    test: quick
spec:
  volumeSnapshotClassName: volumesnapshotclass-delete
  source:
    persistentVolumeClaimName: quick-test-pvc
EOF

echo "   Waiting 10 seconds..."
sleep 10

echo ""
echo "3️⃣  Updating snapshot (watch for UPDATE event)..."
kubectl --kubeconfig="$KUBECONFIG" annotate volumesnapshot quick-test-snapshot \
  -n "$NAMESPACE" test-annotation="updated-$(date +%s)" --overwrite

echo "   Waiting 5 seconds..."
sleep 5

echo ""
echo "4️⃣  Deleting snapshot (watch for DELETE event)..."
kubectl --kubeconfig="$KUBECONFIG" delete volumesnapshot quick-test-snapshot -n "$NAMESPACE"

echo "   Waiting 5 seconds..."
sleep 5

echo ""
echo "5️⃣  Cleaning up PVC..."
kubectl --kubeconfig="$KUBECONFIG" delete pvc quick-test-pvc -n "$NAMESPACE"

echo ""
echo "✅ Quick test complete!"

