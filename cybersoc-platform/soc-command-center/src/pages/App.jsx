import { Routes, Route } from 'react-router-dom'
import Layout from './components/Layout'
import Dashboard from './pages/Dashboard'
import Incidents from './pages/Incidents'
import Alerts from './pages/Alerts'
import Assets from './pages/Assets'
import ThreatHunting from './pages/ThreatHunting'
import Compliance from './pages/Compliance'
import Executive from './pages/Executive'
import Integrations from './pages/Integrations'

export default function App() {
  return (
    <Routes>
      <Route path="/" element={<Layout />}>
        <Route index element={<Dashboard />} />
        <Route path="incidents" element={<Incidents />} />
        <Route path="alerts" element={<Alerts />} />
        <Route path="assets" element={<Assets />} />
        <Route path="threat-hunting" element={<ThreatHunting />} />
        <Route path="compliance" element={<Compliance />} />
        <Route path="executive" element={<Executive />} />
        <Route path="integrations" element={<Integrations />} />
      </Route>
    </Routes>
  )
}
