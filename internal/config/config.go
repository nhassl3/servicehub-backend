package config

import (
	"fmt"
	"time"

	"github.com/spf13/viper"
)

// Config holds all application configuration.
// Public, non-sensitive values are read from a YAML file (e.g. config/local.yaml).
// Secrets (passwords, keys) are read from a .env file and merged on top.
type Config struct {
	Environment string
	Server      ServerConfig
	DB          DBConfig
	Redis       RedisConfig
	Auth        AuthConfig
	Log         LogConfig
	MinIO       MinIOConfig
	Kafka       KafkaConfig
	SMTP        SMTPConfig
	ELS         ElasticSearchConfig
	Clickhouse  ClickhouseConfig
	Migrations  MigrationsConfig
}

type ServerConfig struct {
	GRPCPort,
	HTTPPort,
	PPROFPort string
}

type DBConfig struct {
	Host  string
	Port  int
	User, // secret — from .env
	Password, // secret — from .env
	Name, // secret — from .env
	SSLMode string
}

type RedisConfig struct {
	Addr,
	Username, // secret — from .env
	Password string // secret — from .env
	DB  int
	TTL RedisTTL
}

type RedisTTL struct {
	User,
	Admin,
	Categories,
	AuthBlock,
	Product,
	Claim,
	Code,
	ResetPassword time.Duration
}

type AuthConfig struct {
	PasetoKey string // secret — from .env
	AccessTokenTTL,
	RefreshTokenTTL time.Duration
	// EmailResetWindow limits how long after registration a user may change the
	// (still unverified) email themselves. Later only support can do it.
	EmailResetWindow time.Duration
}

type LogConfig struct {
	Level string
}

type MinIOConfig struct {
	Endpoint,
	AccessKey,
	SecretKey,
	Bucket string
	UseSSL bool
}

type KafkaConfig struct {
	Brokers []string
	GroupID string
	Topics  TopicsConfig
}

type TopicsConfig struct {
	Events []string
	Notifications,
	NotificationsDLQ string
}

type SMTPConfig struct {
	Host      string
	Port      int
	FromEmail string
	Username  string
	Password  string
}

type ElasticSearchConfig struct {
	Hosts []string
	Username,
	Password string
}

type ClickhouseConfig struct {
	Hosts []string
	Username,
	Database,
	Password string
	ClientInfo ClientInfo
	TLS        bool
}

type ClientInfo struct {
	Product,
	Version string
}

type MigrationsConfig struct {
	PostgresPath,
	ClickhousePath string
}

// Load reads public configuration from a YAML file and secrets from an env file.
//
//	configFile — path to the YAML file, e.g. "config/local.yaml"
//	envFile    — path to the secrets .env file, e.g. ".env"
func Load(configFile, envFile string) (*Config, error) {
	// ── YAML: public / non-sensitive settings ────────────────────────────────
	yv := viper.New()
	yv.SetConfigFile(configFile)
	yv.SetDefault("server.grpc_port", ":9090")
	yv.SetDefault("server.http_port", ":8080")
	yv.SetDefault("server.pprof_port", ":6060")
	yv.SetDefault("db.port", 5432)
	yv.SetDefault("db.ssl_mode", "disable")
	yv.SetDefault("auth.access_token_ttl", "15m")
	yv.SetDefault("auth.refresh_token_ttl", "168h")
	yv.SetDefault("auth.email_reset_window", "72h")
	yv.SetDefault("redis.db", 0)
	yv.SetDefault("log.level", "info")
	yv.SetDefault("redis.ttl.user", "15m")
	yv.SetDefault("redis.ttl.categories", "1h")
	yv.SetDefault("redis.ttl.auth_block", "5m")
	yv.SetDefault("redis.ttl.product", "5m")
	yv.SetDefault("redis.ttl.claim", "20m")
	yv.SetDefault("redis.ttl.admin", "15m")
	yv.SetDefault("redis.ttl.code", "5m")
	yv.SetDefault("redis.ttl.reset_password", "15m")
	yv.SetDefault("minio.endpoint", "localhost:9000")
	yv.SetDefault("minio.use_ssl", "true")
	yv.SetDefault("smtp.host", "smtp.yandex.ru")
	yv.SetDefault("smtp.port", 587)
	yv.SetDefault("clickhouse.client.product", "example-clickhouse-servicehub")
	yv.SetDefault("clickhouse.client.version", "v0.1.0d")

	if err := yv.ReadInConfig(); err != nil {
		return nil, fmt.Errorf("config: read yaml %q: %w", configFile, err)
	}

	if err := yv.BindEnv("db.host", "DB_HOST"); err != nil {
		return nil, fmt.Errorf("config: bind env DB_HOST: %w", err)
	}
	if err := yv.BindEnv("db.port", "DB_PORT"); err != nil {
		return nil, fmt.Errorf("config: bind env DB_PORT: %w", err)
	}
	if err := yv.BindEnv("redis.addr", "REDIS_ADDR"); err != nil {
		return nil, fmt.Errorf("config: bind env REDIS_ADDR: %w", err)
	}
	if err := yv.BindEnv("minio.endpoint", "MINIO_ENDPOINT"); err != nil {
		return nil, fmt.Errorf("config: bind env MINIO_ENDPOINT: %w", err)
	}

	// ── .env: secrets ─────────────────────────────────────────────────────────
	ev := viper.New()
	ev.SetConfigFile(envFile)
	ev.SetConfigType("env")
	if err := ev.ReadInConfig(); err != nil {
		return nil, fmt.Errorf("config: read env %q: %w", envFile, err)
	}

	// ── Assemble ──────────────────────────────────────────────────────────────
	cfg := &Config{}
	cfg.Environment = yv.GetString("environment")
	cfg.Server.GRPCPort = yv.GetString("server.grpc_port")
	cfg.Server.HTTPPort = yv.GetString("server.http_port")
	cfg.Server.PPROFPort = yv.GetString("server.pprof_port")

	cfg.DB.Host = yv.GetString("db.host")
	cfg.DB.Port = yv.GetInt("db.port")
	cfg.DB.SSLMode = yv.GetString("db.ssl_mode")
	cfg.DB.User = ev.GetString("DB_USER")
	cfg.DB.Password = ev.GetString("DB_PASSWORD")
	cfg.DB.Name = ev.GetString("DB_NAME")

	cfg.Redis.Addr = yv.GetString("redis.addr")
	cfg.Redis.Username = ev.GetString("REDIS_APP_USER")
	cfg.Redis.Password = ev.GetString("REDIS_APP_PASSWORD")
	cfg.Redis.DB = yv.GetInt("redis.db")

	// Redis TTL
	cfg.Redis.TTL.User = yv.GetDuration("redis.ttl.user")
	cfg.Redis.TTL.Categories = yv.GetDuration("redis.ttl.categories")
	cfg.Redis.TTL.AuthBlock = yv.GetDuration("redis.ttl.auth_block")
	cfg.Redis.TTL.Product = yv.GetDuration("redis.ttl.product")
	cfg.Redis.TTL.Admin = yv.GetDuration("redis.ttl.admin")
	cfg.Redis.TTL.Claim = yv.GetDuration("redis.ttl.claim")
	cfg.Redis.TTL.Code = yv.GetDuration("redis.ttl.code")
	cfg.Redis.TTL.ResetPassword = yv.GetDuration("redis.ttl.reset_password")

	cfg.Auth.AccessTokenTTL = yv.GetDuration("auth.access_token_ttl")
	cfg.Auth.RefreshTokenTTL = yv.GetDuration("auth.refresh_token_ttl")
	cfg.Auth.EmailResetWindow = yv.GetDuration("auth.email_reset_window")
	cfg.Auth.PasetoKey = ev.GetString("PASETO_KEY")

	cfg.MinIO.Endpoint = yv.GetString("minio.endpoint")
	cfg.MinIO.AccessKey = ev.GetString("MINIO_ACCESS_KEY")
	cfg.MinIO.SecretKey = ev.GetString("MINIO_SECRET_KEY")
	cfg.MinIO.Bucket = yv.GetString("minio.bucket")
	cfg.MinIO.UseSSL = yv.GetBool("minio.use_ssl")

	cfg.Kafka.Brokers = yv.GetStringSlice("kafka.brokers")
	cfg.Kafka.GroupID = yv.GetString("kafka.group_id")
	cfg.Kafka.Topics.Events = yv.GetStringSlice("kafka.topics.events")
	cfg.Kafka.Topics.Notifications = yv.GetString("kafka.topics.notifications")
	cfg.Kafka.Topics.NotificationsDLQ = yv.GetString("kafka.topics.notifications_dlq")

	cfg.SMTP.Host = yv.GetString("smtp.host")
	cfg.SMTP.Port = yv.GetInt("smtp.port")
	cfg.SMTP.FromEmail = ev.GetString("SMTP_FROM")
	cfg.SMTP.Username = ev.GetString("SMTP_USERNAME")
	cfg.SMTP.Password = ev.GetString("SMTP_Password")

	cfg.ELS.Hosts = yv.GetStringSlice("els.hosts")
	cfg.ELS.Username = ev.GetString("ELS_USERNAME")
	cfg.ELS.Password = ev.GetString("ELS_PASSWORD")

	cfg.Clickhouse.Hosts = yv.GetStringSlice("clickhouse.hosts")
	cfg.Clickhouse.Username = ev.GetString("CLICKHOUSE_USER")
	cfg.Clickhouse.Database = ev.GetString("CLICKHOUSE_DB")
	cfg.Clickhouse.Password = ev.GetString("CLICKHOUSE_PASSWORD")
	cfg.Clickhouse.ClientInfo.Product = yv.GetString("clickhouse.client.product")
	cfg.Clickhouse.ClientInfo.Version = yv.GetString("clickhouse.client.version")
	cfg.Clickhouse.TLS = yv.GetBool("clickhouse.tls")

	cfg.Migrations.PostgresPath = yv.GetString("migrations.postgres_path")
	cfg.Migrations.ClickhousePath = yv.GetString("migrations.clickhouse_path")

	cfg.Log.Level = yv.GetString("log.level")

	return cfg, nil
}
