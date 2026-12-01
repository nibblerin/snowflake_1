variable "create_secure_view" {
  type        = bool
  description = "Создать secure view. Включать после SQL-файлов слоя GOLD (таблица FACT_FLIGHT уже существует)"
  default     = false
}
variable "project_id" {
  type        = string
  description = "ID проекта Google Cloud"
}

variable "region" {
  type        = string
  description = "Регион бакета (лучше близкий к региону Snowflake)"
  default     = "europe-west3"
}

variable "bucket_name" {
  type        = string
  description = "Глобально уникальное имя бакета"
}

variable "snowflake_org" {
  type        = string
  description = "Первая часть account identifier (orgname-accountname): orgname"
}

variable "snowflake_account" {
  type        = string
  description = "Вторая часть account identifier: accountname"
}

variable "snowflake_user" {
  type        = string
  description = "Пользователь Snowflake, под которым работает Terraform (аутентификация по ключу)"
}

variable "snowflake_role" {
  type        = string
  description = "Основная роль Snowflake для обычных операций Terraform"
  default     = "SYSADMIN"
}

variable "snowflake_accountadmin_role" {
  type        = string
  description = "Роль Snowflake для account-level операций"
  default     = "ACCOUNTADMIN"
}

variable "snowflake_private_key_path" {
  type        = string
  description = "Путь к приватному ключу (.p8) пользователя Terraform"
  sensitive   = true
}

variable "snowflake_database" {
  type        = string
  description = "База данных DWH"
  default     = "DWH_DB"
}

variable "snowflake_raw_schema" {
  type        = string
  description = "Схема RAW"
  default     = "BRONZE"
}

variable "raw_table" {
  type        = string
  description = "Таблица RAW, в которую грузит pipe"
  default     = "DATA_RAW"
}

variable "upload_dataset" {
  type        = bool
  description = "Залить локальный CSV в бакет в префикс batch/ (для первичной загрузки через COPY)"
  default     = false
}

variable "dataset_path" {
  type        = string
  description = "Путь к локальному CSV относительно каталога terraform/"
  default     = "../data/Airline_Dataset.csv"
}

variable "enable_snowpipe" {
  type        = bool
  description = "Создать Pub/Sub, notification integration и права (фаза 1 для Snowpipe)"
  default     = false
}

variable "create_pipe" {
  type        = bool
  description = "Создать сам pipe. Включать после выполнения sql/02_raw.sql (таблица и stage уже существуют)"
  default     = false
}
variable "analyst_roles" {
  type        = list(string)
  description = "Аналитические роли для RLS"
  default     = ["ANALYST_DE", "ANALYST_US"]
}