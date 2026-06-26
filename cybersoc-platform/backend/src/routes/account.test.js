const express = require('express');
const request = require('supertest');

const mockConnect = jest.fn();

jest.mock('pg', () => ({
  Pool: jest.fn(() => ({
    connect: mockConnect
  }))
}));

const accountRoutes = require('./account');

function app() {
  const a = express();
  a.use(express.json());
  a.use('/account', accountRoutes);
  return a;
}

describe('account routes', () => {
  beforeEach(() => {
    mockConnect.mockReset();
  });

  it('returns HTTP 400 for an empty change-password payload before touching the database', async () => {
    const res = await request(app())
      .post('/account/change-password')
      .send({});

    expect(res.status).toBe(400);
    expect(res.body).toEqual({
      success: false,
      message: 'Email is required.'
    });
    expect(mockConnect).not.toHaveBeenCalled();
  });
});
