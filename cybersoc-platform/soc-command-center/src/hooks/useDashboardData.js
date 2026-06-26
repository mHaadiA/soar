import { useState, useEffect } from 'react'
import { dashboardAPI } from '../services/api'

export function useDashboardData(refreshInterval = 30000) {
  const [data, setData] = useState(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)

  const fetchData = async () => {
    try {
      setLoading(true)
      const response = await dashboardAPI.getCommandCenter()
      setData(response.data)
      setError(null)
    } catch (err) {
      setError(err.message || 'Failed to fetch dashboard data')
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    fetchData()

    if (refreshInterval > 0) {
      const interval = setInterval(fetchData, refreshInterval)
      return () => clearInterval(interval)
    }
  }, [refreshInterval])

  const refresh = () => fetchData()

  return { data, loading, error, refresh }
}

export default useDashboardData
