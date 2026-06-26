import { useState, useEffect, useCallback, type FormEvent } from 'react';
import { Users, Shield, Lock, Plus, ChevronRight } from 'lucide-react';
import { api } from '../../services/api';
import FormModal, { Field, TextField, SelectField } from './FormModal';
import type { Role, ShellProps, User } from '../../types';

export default function UserManagement({ onOpenDrawer, onNavigate }: ShellProps) {
  const [users, setUsers] = useState<User[]>([]);
  const [roles, setRoles] = useState<Role[]>([]);
  const [showCreate, setShowCreate] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const emptyForm = { email: '', password: '', fullName: '', department: 'Security', title: 'Analyst', role: 'analyst', status: 'active' as User['status'] };
  const [form, setForm] = useState(emptyForm);

  const loadData = useCallback(
    () =>
      Promise.all([api.getUsers(), api.getRoles()])
        .then(([u, r]) => { setUsers(u); setRoles(r); })
        .catch(() => { setUsers([]); setRoles([]); }),
    []
  );

  useEffect(() => { void loadData(); }, [loadData]);

  const submitCreate = async (event: FormEvent) => {
    event.preventDefault();
    if (!form.email.trim() || !form.password.trim()) {
      setError('Email and password are required.');
      return;
    }
    setSubmitting(true);
    setError(null);
    try {
      await api.createUser({
        email: form.email.trim(),
        password: form.password,
        fullName: form.fullName.trim() || undefined,
        department: form.department.trim() || undefined,
        title: form.title.trim() || undefined,
        role: form.role || undefined,
        status: form.status,
      });
      await loadData();
      setShowCreate(false);
      setForm(emptyForm);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to create user.');
    } finally {
      setSubmitting(false);
    }
  };

  const card = 'rounded-lg border border-soc-border bg-soc-container';

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h2 className="text-lg font-semibold text-soc-text">User Management</h2>
          <p className="mt-0.5 text-sm text-soc-text-dim">Manage operators, reviewers, and role-based access control.</p>
        </div>
        <button
          className="flex h-8 items-center gap-1.5 rounded-lg bg-soc-blue px-3 text-xs font-semibold text-soc-base transition hover:opacity-90"
          onClick={() => { setError(null); setForm(emptyForm); setShowCreate(true); }}
        >
          <Plus className="h-3.5 w-3.5" /> Add User
        </button>
      </div>

      {showCreate && (
        <FormModal
          title="Add user"
          description="Create a user account. The password is hashed server-side (bcrypt)."
          submitLabel="Create user"
          submitting={submitting}
          error={error}
          onClose={() => setShowCreate(false)}
          onSubmit={submitCreate}
        >
          <Field label="Email"><TextField type="email" value={form.email} onChange={(v) => setForm((f) => ({ ...f, email: v }))} placeholder="analyst@cybersoc.local" required /></Field>
          <Field label="Password"><TextField type="password" value={form.password} onChange={(v) => setForm((f) => ({ ...f, password: v }))} placeholder="Temporary password" required /></Field>
          <Field label="Full name"><TextField value={form.fullName} onChange={(v) => setForm((f) => ({ ...f, fullName: v }))} placeholder="Jane Doe" /></Field>
          <div className="grid grid-cols-2 gap-3">
            <Field label="Department"><TextField value={form.department} onChange={(v) => setForm((f) => ({ ...f, department: v }))} /></Field>
            <Field label="Title"><TextField value={form.title} onChange={(v) => setForm((f) => ({ ...f, title: v }))} /></Field>
          </div>
          <div className="grid grid-cols-2 gap-3">
            <Field label="Role"><SelectField value={form.role} onChange={(v) => setForm((f) => ({ ...f, role: v }))} options={roles.length ? roles.map((r) => r.roleName) : ['admin', 'analyst', 'responder', 'hunter']} /></Field>
            <Field label="Status"><SelectField value={form.status} onChange={(v) => setForm((f) => ({ ...f, status: v as User['status'] }))} options={['active', 'inactive', 'locked']} /></Field>
          </div>
        </FormModal>
      )}

      {/* KPI row */}
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Total Users', value: users.length, icon: Users, accent: 'text-soc-blue' },
          { label: 'Active Users', value: users.filter((u) => u.status === 'active').length, icon: Users, accent: 'text-emerald-400' },
          { label: 'Roles', value: roles.length, icon: Shield, accent: 'text-soc-amber' },
          { label: 'Permissions', value: roles.length, icon: Lock, accent: 'text-soc-red' }
        ].map((stat) => {
          const Icon = stat.icon;
          return (
            <div key={stat.label} className={`${card} p-4`}>
              <div className="flex items-center justify-between">
                <span className="text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">{stat.label}</span>
                <Icon className={`h-4 w-4 ${stat.accent}`} />
              </div>
              <div className="mt-2 text-2xl font-semibold text-soc-text">{stat.value}</div>
            </div>
          );
        })}
      </div>

      {/* Users table + roles */}
      <div className="grid gap-4 xl:grid-cols-[1.2fr_0.8fr]">
        {/* Users */}
        <div className={`${card} overflow-hidden`}>
          <div className="flex items-center justify-between border-b border-soc-border px-4 py-3">
            <div>
              <div className="text-sm font-semibold text-soc-text">Users</div>
              <div className="mt-0.5 text-xs text-soc-text-dim">Click any row to inspect identity and access details</div>
            </div>
            <button className="rounded border border-soc-border bg-soc-surface px-2.5 py-1 text-[11px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text" onClick={() => onNavigate?.('settings')}>Settings</button>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full">
              <thead>
                <tr className="border-b border-soc-border">
                  {['User', 'Department', 'Title', 'Status', 'Last Login', ''].map((h, i) => (
                    <th key={i} className="px-4 py-2.5 text-left text-[10px] font-semibold uppercase tracking-widest text-soc-border-light">{h}</th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {users.length === 0 ? (
                  <tr><td colSpan={6} className="px-4 py-6 text-sm text-soc-border-light">No users loaded yet.</td></tr>
                ) : (
                  users.map((user) => (
                    <tr
                      key={user.id}
                      className="h-9 cursor-pointer border-b border-soc-border/50 transition hover:bg-soc-container-high"
                      onClick={() => onOpenDrawer?.({ kind: 'packet', title: user.fullName ?? user.email, summary: 'Identity and access details.', detail: `${user.department ?? 'Unknown'} · ${user.title ?? 'Unassigned'}`, module: 'users' })}
                    >
                      <td className="px-4 py-2">
                        <div className="text-sm font-semibold text-soc-text">{user.fullName}</div>
                        <div className="text-[11px] text-soc-text-dim">{user.email}</div>
                      </td>
                      <td className="px-4 py-2 text-sm text-soc-text-dim">{user.department}</td>
                      <td className="px-4 py-2 text-sm text-soc-text-dim">{user.title}</td>
                      <td className="px-4 py-2">
                        <span className={`rounded border px-2 py-0.5 text-[10px] font-semibold uppercase ${user.status === 'active' ? 'border-emerald-400/30 bg-emerald-400/10 text-emerald-400' : 'border-soc-red/30 bg-soc-red/10 text-soc-red'}`}>
                          {user.status}
                        </span>
                      </td>
                      <td className="px-4 py-2 font-soc-mono text-[11px] text-soc-text-dim">{user.lastLogin ? new Date(user.lastLogin).toLocaleString() : 'Never'}</td>
                      <td className="px-4 py-2">
                        <button className="text-[11px] font-semibold text-soc-blue hover:underline"
                          onClick={(e) => { e.stopPropagation(); onOpenDrawer?.({ kind: 'packet', title: user.fullName ?? user.email, summary: 'User access and role details.', detail: `${user.department ?? 'Unknown'} · ${user.title ?? 'Unassigned'}`, module: 'users' }); }}>
                          Edit
                        </button>
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>

        {/* Roles + workflows */}
        <div className="space-y-3">
          <div className={`${card} p-4`}>
            <div className="mb-3 flex items-center justify-between">
              <div className="text-sm font-semibold text-soc-text">Role Catalog</div>
              <button className="flex h-7 items-center gap-1 rounded-lg border border-soc-border bg-soc-surface px-2 text-[11px] font-semibold text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text"
                onClick={() => onOpenDrawer?.({ kind: 'approval', title: 'Create role', summary: 'Open the role creation drawer.', module: 'users' })}>
                <Plus className="h-3 w-3" /> Create role
              </button>
            </div>
            {roles.length === 0 ? (
              <div className="rounded-lg border border-dashed border-soc-border bg-soc-surface p-4 text-sm text-soc-border-light">No roles loaded yet.</div>
            ) : (
              <div className="space-y-1.5">
                {roles.map((role) => (
                  <button
                    key={role.id}
                    className="flex w-full items-center justify-between rounded-lg border border-soc-border bg-soc-surface p-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5"
                    onClick={() => onOpenDrawer?.({ kind: 'packet', title: role.roleName, summary: 'Role details.', detail: role.description ?? 'No description.', module: 'users' })}
                  >
                    <div>
                      <div className="text-sm font-medium text-soc-text">{role.roleName}</div>
                      <div className="text-[11px] text-soc-text-dim">{role.description}</div>
                    </div>
                    {role.isSystemRole && <span className="rounded border border-soc-blue/20 bg-soc-blue/10 px-2 py-0.5 text-[10px] font-semibold text-soc-blue">System</span>}
                  </button>
                ))}
              </div>
            )}
          </div>

          <div className={`${card} p-4`}>
            <div className="mb-2 text-sm font-semibold text-soc-text">Access Workflows</div>
            <div className="space-y-1.5">
              {[
                { label: 'Invite user', target: 'settings' as const },
                { label: 'Review permissions', target: 'settings' as const },
                { label: 'Open reports', target: 'reports' as const }
              ].map((item) => (
                <button key={item.label} className="flex h-9 w-full items-center justify-between rounded-lg border border-soc-border bg-soc-surface px-3 text-left transition hover:border-soc-blue/40 hover:bg-soc-blue/5" onClick={() => onNavigate?.(item.target)}>
                  <span className="text-sm font-medium text-soc-text">{item.label}</span>
                  <ChevronRight className="h-4 w-4 text-soc-border-light" />
                </button>
              ))}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
