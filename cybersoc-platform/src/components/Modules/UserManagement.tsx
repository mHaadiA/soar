import { useState, useEffect } from 'react';
import { Users, Shield, Lock, ArrowRight, Sparkles } from 'lucide-react';
import { api } from '../../services/api';
import type { Role, ShellProps, User } from '../../types';

export default function UserManagement({ onOpenDrawer, onNavigate }: ShellProps) {
  const [users, setUsers] = useState<User[]>([]);
  const [roles, setRoles] = useState<Role[]>([]);

  useEffect(() => {
    void Promise.all([api.getUsers(), api.getRoles()])
      .then(([loadedUsers, loadedRoles]) => {
        setUsers(loadedUsers);
        setRoles(loadedRoles);
      })
      .catch(() => {
        setUsers([]);
        setRoles([]);
      });
  }, []);

  const panel = 'rounded-[1.75rem] border border-white/10 bg-white/[0.04] p-6 shadow-[0_20px_70px_rgba(0,0,0,0.22)] backdrop-blur-xl';

  return (
    <div className="space-y-6">
      <div className="overflow-hidden rounded-[2rem] border border-white/10 bg-[radial-gradient(circle_at_top_right,_rgba(34,211,238,0.14),_transparent_30%),linear-gradient(135deg,rgba(15,23,42,0.96),rgba(2,6,23,0.94))] p-6 shadow-[0_30px_90px_rgba(0,0,0,0.28)]">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <div className="text-xs uppercase tracking-[0.32em] text-cyan-200/80">Identity & Access</div>
            <h2 className="mt-3 text-3xl font-semibold text-white sm:text-4xl">User Management</h2>
            <p className="mt-3 max-w-2xl text-sm leading-6 text-slate-300">
              Manage operators, reviewers, and role-based access control from a single command surface.
            </p>
          </div>
          <button
            className="rounded-2xl border border-white/10 bg-white/5 px-4 py-3 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
            onClick={() =>
              onOpenDrawer?.({
                kind: 'approval',
                title: 'Add user',
                summary: 'Open the user onboarding drawer.',
                detail: 'Stage an invite, role assignment, and onboarding checklist.',
                module: 'users'
              })
            }
          >
            Add user
          </button>
        </div>
        <div className="mt-5 flex flex-wrap gap-2">
          <span className="rounded-full border border-cyan-400/20 bg-cyan-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-cyan-200">Live</span>
          <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">Operator roster</span>
          <span className="rounded-full border border-emerald-400/20 bg-emerald-400/10 px-3 py-1 text-xs uppercase tracking-[0.18em] text-emerald-200">Updated now</span>
        </div>
      </div>

      <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-4">
        {[
          { label: 'Total Users', value: users.length, icon: Users, detail: 'Open user administration.' },
          { label: 'Active Users', value: users.filter((u) => u.status === 'active').length, icon: Sparkles, detail: 'Inspect active identities.' },
          { label: 'Roles', value: roles.length, icon: Shield, detail: 'Review role definitions.' },
          { label: 'Permissions', value: roles.length, icon: Lock, detail: 'Open permission matrix.' }
        ].map((stat, idx) => {
          const Icon = stat.icon;
          return (
            <button
              key={idx}
              className="rounded-[1.5rem] border border-white/10 bg-white/[0.04] p-6 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
              onClick={() =>
                onOpenDrawer?.({
                  kind: 'packet',
                  title: stat.label,
                  summary: stat.detail,
                  detail: 'Quick path to identity operations.',
                  module: 'users'
                })
              }
            >
              <Icon className="mb-4 h-8 w-8 text-cyan-300" />
              <div className="text-sm text-slate-400">{stat.label}</div>
              <div className="text-3xl font-bold text-white">{stat.value}</div>
              <div className="mt-3 flex items-center gap-2 text-xs uppercase tracking-[0.2em] text-slate-400">
                Open
                <ArrowRight className="h-3 w-3" />
              </div>
            </button>
          );
        })}
      </div>

      <div className="grid gap-6 xl:grid-cols-[1.2fr_0.8fr]">
        <div className={panel}>
          <div className="mb-5 flex items-center justify-between">
            <div>
              <h3 className="text-xl font-semibold text-white">Users</h3>
              <p className="mt-1 text-sm text-slate-400">Click any row to inspect identity and access details.</p>
            </div>
            <button
              className="rounded-2xl border border-white/10 bg-white/5 px-4 py-2 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
              onClick={() => onNavigate?.('settings')}
            >
              Open settings
            </button>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full">
              <thead>
                <tr className="border-b border-white/10">
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">User</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Department</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Title</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Status</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Last Login</th>
                  <th className="px-4 py-3 text-left text-xs font-medium uppercase tracking-[0.2em] text-slate-400">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-white/5">
                {users.length ? users.map((user) => (
                  <tr
                    key={user.id}
                    className="cursor-pointer hover:bg-white/5"
                    onClick={() =>
                      onOpenDrawer?.({
                        kind: 'packet',
                        title: user.fullName ?? user.email,
                        summary: 'Inspect identity and access details.',
                        detail: `${user.department ?? 'Unknown'} • ${user.title ?? 'Unassigned'}`,
                        module: 'users'
                      })
                    }
                  >
                    <td className="px-4 py-4">
                      <div>
                        <div className="font-medium text-white">{user.fullName}</div>
                        <div className="text-sm text-slate-400">{user.email}</div>
                      </div>
                    </td>
                    <td className="px-4 py-4 text-sm text-white">{user.department}</td>
                    <td className="px-4 py-4 text-sm text-white">{user.title}</td>
                    <td className="px-4 py-4">
                      <span className={`rounded-full px-2 py-1 text-xs font-medium ${user.status === 'active' ? 'bg-emerald-500/10 text-emerald-300' : 'bg-rose-500/10 text-rose-300'}`}>
                        {user.status}
                      </span>
                    </td>
                    <td className="px-4 py-4 text-sm text-slate-400">{user.lastLogin ? new Date(user.lastLogin).toLocaleString() : 'Never'}</td>
                    <td className="px-4 py-4">
                      <button
                        className="text-cyan-300 hover:text-cyan-200 text-sm font-medium"
                        onClick={(event) => {
                          event.stopPropagation();
                          onOpenDrawer?.({
                            kind: 'packet',
                            title: user.fullName ?? user.email,
                            summary: 'Inspect user access and role details.',
                            detail: `${user.department ?? 'Unknown'} • ${user.title ?? 'Unassigned'}`,
                            module: 'users'
                          });
                        }}
                      >
                        Edit
                      </button>
                    </td>
                  </tr>
                )) : (
                  <tr>
                    <td colSpan={6} className="px-4 py-6 text-sm text-slate-400">No users loaded yet.</td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </div>

        <div className="space-y-6">
          <div className={panel}>
            <div className="mb-5 flex items-center justify-between">
              <div>
                <h3 className="text-xl font-semibold text-white">Role Catalog</h3>
                <p className="mt-1 text-sm text-slate-400">Role definitions and quick access to role details.</p>
              </div>
              <button
                className="rounded-2xl border border-white/10 bg-white/5 px-4 py-2 text-sm font-medium text-white transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                onClick={() => onOpenDrawer?.({ kind: 'approval', title: 'Create role', summary: 'Open the role creation drawer.', module: 'users' })}
              >
                Create role
              </button>
            </div>
            <div className="space-y-3">
              {roles.length ? roles.map((role) => (
                <button
                  key={role.id}
                  className="flex w-full items-center justify-between rounded-2xl border border-white/10 bg-slate-950/40 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                  onClick={() =>
                    onOpenDrawer?.({
                      kind: 'packet',
                      title: role.roleName,
                      summary: 'Open role details.',
                      detail: role.description ?? 'No description available.',
                      module: 'users'
                    })
                  }
                >
                  <div>
                    <div className="font-medium text-white">{role.roleName}</div>
                    <div className="mt-1 text-sm text-slate-400">{role.description}</div>
                  </div>
                  {role.isSystemRole && <span className="rounded-full bg-cyan-400/10 px-3 py-1 text-xs font-medium text-cyan-200">System</span>}
                </button>
              )) : <div className="rounded-2xl border border-dashed border-white/10 bg-slate-950/30 px-4 py-6 text-sm text-slate-400">No roles loaded yet.</div>}
            </div>
          </div>

          <div className={panel}>
            <div className="mb-5 flex items-center justify-between">
              <div>
                <h3 className="text-xl font-semibold text-white">Access Workflows</h3>
                <p className="mt-1 text-sm text-slate-400">The common next steps operators need.</p>
              </div>
              <Sparkles className="h-5 w-5 text-cyan-300" />
            </div>
            <div className="space-y-3">
              {[
                { label: 'Invite user', target: 'settings' as const },
                { label: 'Review permissions', target: 'settings' as const },
                { label: 'Open reports', target: 'reports' as const }
              ].map((item) => (
                <button
                  key={item.label}
                  className="flex w-full items-center justify-between rounded-2xl border border-white/10 bg-slate-950/40 px-4 py-4 text-left transition hover:border-cyan-400/30 hover:bg-cyan-400/10"
                  onClick={() => onNavigate?.(item.target)}
                >
                  <div>
                    <div className="font-medium text-white">{item.label}</div>
                    <div className="mt-1 text-sm text-slate-400">Open module</div>
                  </div>
                  <ArrowRight className="h-4 w-4 text-slate-400" />
                </button>
              ))}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
