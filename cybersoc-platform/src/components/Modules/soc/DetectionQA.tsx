import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function DetectionQA(props: ShellProps) {
  return <SocWorkspace {...props} title="Detection Engineering and MITRE" subtitle="Rule health, QA outcomes, coverage, and findings." endpoint="detection-qa" grafanaHint="Day 24 detection QA" />;
}
