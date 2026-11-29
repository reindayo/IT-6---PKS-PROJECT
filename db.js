'use strict';

require('dotenv').config();

const { Pool, types } = require('pg');

// By default PostgreSQL BIGINT (type 20) and NUMERIC (type 1700) arrive in
// JavaScript as text like "17" or "1499.00". These two lines turn them into
// real numbers, so the rest of the code never has to convert them by hand.
types.setTypeParser(20, (value) => Number(value));
types.setTypeParser(1700, (value) => Number(value));

const config = {
  host: process.env.DB_HOST || '127.0.0.1',
  port: Number(process.env.DB_PORT || 5432),
  database: process.env.DB_NAME || 'pks_resort',
  user: process.env.DB_USER || 'postgres',
  password: process.env.DB_PASSWORD || '',
  max: 10
};

const pool = new Pool(config);

if (!config.password || config.password === 'replace_with_your_local_password') {
  console.warn('DB_PASSWORD is not set in .env. Edit .env with your local PostgreSQL password, then restart the server.');
}

pool.on('error', (error) => {
  console.error('Unexpected PostgreSQL pool error:', error.message);
});

module.exports = pool;
