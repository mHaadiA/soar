// Two separate projects so unit tests stay fast (mocked DB/Redis) while
// integration tests run against a real, disposable Postgres.
//   npm test                -> unit only
//   npm run test:integration -> integration only (needs Postgres + DATABASE_URL)
//   npm run test:all         -> both
module.exports = {
  projects: [
    {
      displayName: 'unit',
      testEnvironment: 'node',
      rootDir: __dirname,
      testMatch: ['<rootDir>/src/**/*.test.js'],
      testPathIgnorePatterns: ['/node_modules/', '\\.integration\\.test\\.js$'],
      clearMocks: true,
      setupFiles: ['<rootDir>/jest.setup.js']
    },
    {
      displayName: 'integration',
      testEnvironment: 'node',
      rootDir: __dirname,
      testMatch: ['<rootDir>/src/**/*.integration.test.js'],
      clearMocks: true,
      setupFiles: ['<rootDir>/jest.setup.js', '<rootDir>/jest.integration.env.js'],
      globalSetup: '<rootDir>/jest.integration.setup.js'
    }
  ]
};
