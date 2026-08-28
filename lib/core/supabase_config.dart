// Supabase project: ruaxogwiblcwownpfesa
//
// This is the REST/Auth API URL used by supabase_flutter — NOT the PostgreSQL
// connection string. The postgres:// pooler URL is for psql/migrations only and
// must never appear in the app.
//
// The anon key is public by design: it is embedded in every client build and is
// safe to ship. All access control comes from RLS policies (see BUILD_01).
// Never put the service_role key or the database password in this file.

const String supabaseUrl     = 'https://ruaxogwiblcwownpfesa.supabase.co';
const String supabaseAnonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.'
    'eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InJ1YXhvZ3dpYmxjd293bnBmZXNhIiwicm9sZSI6'
    'ImFub24iLCJpYXQiOjE3ODcxNzM2NjIsImV4cCI6MjEwMjc0OTY2Mn0.'
    'e8WzefMlPLkxVeb2Uj-waGKg2Bgx6cxsf7nAH_TP2Xc';
