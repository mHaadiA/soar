import axios from 'axios';

const THEHIVE_API_URL = import.meta.env.VITE_THEHIVE_API_URL || 'http://localhost:9000';
const THEHIVE_API_KEY = import.meta.env.VITE_THEHIVE_API_KEY || '';

const thehiveApi = axios.create({
  baseURL: `${THEHIVE_API_URL}/api`,
  headers: {
    'Authorization': `Bearer ${THEHIVE_API_KEY}`,
    'Content-Type': 'application/json',
  },
});

// Get cases
export const getCases = async (params?: { status?: string; limit?: number }) => {
  try {
    const response = await thehiveApi.get('/case', {
      params: {
        status: params?.status || 'Open',
        limit: params?.limit || 50,
      },
    });
    return response.data;
  } catch (error) {
    console.error('Error fetching cases:', error);
    throw error;
  }
};

// Create new case
export const createCase = async (caseData: {
  title: string;
  description: string;
  severity?: number;
  tags?: string[];
}) => {
  try {
    const response = await thehiveApi.post('/case', caseData);
    return response.data;
  } catch (error) {
    console.error('Error creating case:', error);
    throw error;
  }
};

// Update case
export const updateCase = async (caseId: string, updates: any) => {
  try {
    const response = await thehiveApi.patch(`/case/${caseId}`, updates);
    return response.data;
  } catch (error) {
    console.error('Error updating case:', error);
    throw error;
  }
};

export default thehiveApi;
