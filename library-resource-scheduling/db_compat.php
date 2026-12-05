<?php
// Small mysqli-compatible adapter backed by PDO_PGSQL. It keeps the existing
// application's call sites stable while the actual database connection is PostgreSQL.
if (!defined('MYSQLI_ASSOC')) define('MYSQLI_ASSOC', 1);
$GLOBALS['pg_compat_errno'] = 0;
function pgCompatSetErrno($e): void {
    $state = $e instanceof PDOException ? ($e->errorInfo[0] ?? '') : '';
    $GLOBALS['pg_compat_errno'] = ($state === '23505') ? 1062 : 0;
}

class PgCompatResult {
    private PDOStatement $statement;
    public function __construct(PDOStatement $statement) { $this->statement = $statement; }
    public function fetch_assoc() { $row = $this->statement->fetch(PDO::FETCH_ASSOC); return $row === false ? null : $row; }
    public function fetch_all($mode = MYSQLI_ASSOC) { return $this->statement->fetchAll(PDO::FETCH_ASSOC); }
    public function fetch_array($mode = MYSQLI_ASSOC) { return $this->fetch_assoc(); }
    public function num_rows() { return $this->statement->rowCount(); }
}

class PgCompatStatement {
    private PDO $pdo;
    private string $sql;
    private ?PDOStatement $statement = null;
    private array $bound = [];
    public int $insert_id = 0;
    public int $affected_rows = 0;
    public function __construct(PDO $pdo, string $sql) { $this->pdo = $pdo; $this->sql = $sql; }
    public function bind_param(string $types, ...$values): bool {
        // Existing call sites execute immediately after bind_param(), so a value copy is sufficient.
        $this->bound = $values;
        return true;
    }
    public function execute(): bool {
        $GLOBALS['pg_compat_errno'] = 0;
        try {
            $sql = preg_replace('/\bCURDATE\s*\(\s*\)/i', 'CURRENT_DATE', $this->sql);
            $this->statement = $this->pdo->prepare($sql);
            $params = [];
            foreach ($this->bound as $value) $params[] = $value;
            $ok = $this->statement->execute($params);
            $this->affected_rows = $this->statement->rowCount();
            $this->insert_id = 0;
            if (stripos(ltrim($sql), 'INSERT') === 0 && stripos($sql, 'RETURNING') !== false) {
                $id = $this->statement->fetchColumn();
                $this->insert_id = is_numeric($id) ? (int)$id : 0;
            }
            return $ok;
        } catch (Throwable $e) {
            pgCompatSetErrno($e);
            error_log('PostgreSQL statement error: ' . $e->getMessage());
            return false;
        }
    }
    public function get_result() { return $this->statement ? new PgCompatResult($this->statement) : false; }
    public function close(): bool { $this->statement = null; $this->bound = []; return true; }
}

class PgCompatConnection {
    private PDO $pdo;
    public ?string $connect_error = null;
    public int $insert_id = 0;
    public function __construct($host, $user, $pass, $dbname) {
        $port = getenv('DB_PORT') ?: '5432';
        try {
            $this->pdo = new PDO("pgsql:host={$host};port={$port};dbname={$dbname};sslmode=require", $user, $pass, [
                PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
                PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
                PDO::ATTR_EMULATE_PREPARES => false,
            ]);
            $this->pdo->exec("SET TIME ZONE 'Asia/Kuala_Lumpur'");
        } catch (Throwable $e) {
            $this->connect_error = $e->getMessage();
        }
    }
    public function query(string $sql) {
        $GLOBALS['pg_compat_errno'] = 0;
        try {
            $sql = preg_replace('/\bCURDATE\s*\(\s*\)/i', 'CURRENT_DATE', $sql);
            $stmt = $this->pdo->query($sql);
            return $stmt ? new PgCompatResult($stmt) : false;
        } catch (Throwable $e) { pgCompatSetErrno($e); error_log('PostgreSQL query error: ' . $e->getMessage()); return false; }
    }
    public function prepare(string $sql) { return new PgCompatStatement($this->pdo, $sql); }
    public function begin_transaction() { return $this->pdo->beginTransaction(); }
    public function commit() { return $this->pdo->commit(); }
    public function rollback() { return $this->pdo->rollBack(); }
    public function __get($name) {
        if ($name === 'errno') return $GLOBALS['pg_compat_errno'] ?? 0;
        return null;
    }
    public function close() { }
}
