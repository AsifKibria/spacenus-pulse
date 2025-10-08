# Dashboard Namespace Dropdown Fix

## 🚨 Problem

When users log into the Kubernetes Dashboard, they only see "default" in the namespace dropdown, not their own namespace.

**Why?**
- Users have **RoleBinding** (namespace-scoped permissions)
- But Dashboard needs **cluster-level permission** to list namespaces
- Without this, dropdown shows nothing

---

## ✅ Solution

Give users read-only permission to **list namespaces** (cluster-level) while maintaining full isolation.

### What Was Added:

**1. ClusterRole: `namespace-viewer`**
```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: namespace-viewer
rules:
- apiGroups: [""]
  resources: ["namespaces"]
  verbs: ["get", "list", "watch"]  # Read-only!
```

**2. ClusterRoleBinding per user:**
```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: asifkibria-namespace-viewer
roleRef:
  kind: ClusterRole
  name: namespace-viewer
subjects:
- kind: ServiceAccount
  name: asifkibria
  namespace: asifkibria
```

---

## 🔐 Security Impact

### What Users Can NOW Do:
✅ See namespace dropdown in Dashboard
✅ Select their own namespace
✅ View list of all namespaces (names only)

### What Users STILL CANNOT Do:
❌ Access resources in other namespaces (still blocked by RoleBinding)
❌ Delete/modify namespaces
❌ See pods/services in other namespaces

**Key Point:** They can **see** namespace names but **cannot access** resources in them.

### Example:
```bash
# User can list namespaces
kubectl get namespaces
# Shows: default, asifkibria, john, etc.

# But cannot see others' pods
kubectl get pods -n john
# Error: Forbidden

# Can only access their own
kubectl get pods -n asifkibria
# Works! Shows their pods
```

---

## 🛠️ How to Apply

### For Existing Users (Already Fixed):

Script run for: `asifkibria`, `john`

They can now see namespaces in Dashboard dropdown.

### For Future Users:

The `create-user` script now automatically:
1. Creates `namespace-viewer` ClusterRole (if not exists)
2. Creates ClusterRoleBinding for the user
3. User sees dropdown immediately

---

## 🧪 Verify It Works

### Test Permission:
```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

# Can list namespaces?
kubectl auth can-i list namespaces --as=system:serviceaccount:asifkibria:asifkibria
# Should return: yes

# Can access other namespace?
kubectl auth can-i get pods --namespace=john --as=system:serviceaccount:asifkibria:asifkibria
# Should return: no
```

### Test in Dashboard:

1. Login with user token
2. Top left: Click namespace dropdown
3. Should see: default, asifkibria (or their namespace)
4. Select their namespace
5. Can now see their resources

---

## 📋 What Changed in Scripts

### create-user Script:

Added after RoleBinding creation:
```bash
# Create ClusterRoleBinding for namespace visibility
kubectl get clusterrole namespace-viewer &>/dev/null || \
  kubectl create clusterrole namespace-viewer ...

kubectl create clusterrolebinding ${USERNAME}-namespace-viewer \
  --clusterrole=namespace-viewer \
  --serviceaccount=${USERNAME}:${USERNAME}
```

This happens automatically for all new users.

---

## 🆘 Troubleshooting

### User Still Sees Only "default"

**Possible causes:**

1. **ClusterRoleBinding not created**
   ```bash
   kubectl get clusterrolebinding | grep username
   # Should show: username-namespace-viewer
   ```

2. **Token needs refresh**
   - Logout of Dashboard
   - Login again with same token
   - Should work now

3. **Wrong ServiceAccount**
   ```bash
   kubectl get sa -n username
   # Should show: username, default
   ```

4. **Need to wait**
   - RBAC changes take 5-10 seconds
   - Refresh Dashboard

### Fix Manually:

```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

# Create ClusterRoleBinding
kubectl create clusterrolebinding username-namespace-viewer \
  --clusterrole=namespace-viewer \
  --serviceaccount=username:username
```

---

## 📊 Permissions Summary

### Before Fix:

| Permission | Scope | User Has? |
|-----------|-------|-----------|
| List namespaces | Cluster | ❌ No |
| Admin in own namespace | Namespace | ✅ Yes |
| View other namespaces | Namespace | ❌ No |

**Result:** Dropdown shows nothing (no cluster permission)

### After Fix:

| Permission | Scope | User Has? |
|-----------|-------|-----------|
| List namespaces | Cluster | ✅ Yes (read-only) |
| Admin in own namespace | Namespace | ✅ Yes |
| View other namespaces | Namespace | ❌ No |

**Result:** Dropdown shows all namespaces, but user can only access their own

---

## ✅ Summary

**Problem:** Dashboard dropdown empty
**Cause:** No cluster-level namespace list permission
**Fix:** Added `namespace-viewer` ClusterRole with read-only namespace access
**Impact:** Users see dropdown, maintain full isolation
**Applied to:** All existing and future users

**Users can now use the Dashboard properly!** 🎉
