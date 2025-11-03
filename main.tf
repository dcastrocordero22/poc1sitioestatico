################################################################################
# Configuración del Proveedor AWS
# Define la región donde se crearán todos los recursos
################################################################################
provider "aws" {
  region = "us-east-1"  # Virginia, USA - región cercana y con baja latencia
}

################################################################################
# Data Source - Obtener información de la cuenta actual
# Consulta AWS para obtener el ID de cuenta del usuario autenticado
# No crea nada, solo lee información existente
################################################################################
data "aws_caller_identity" "current" {
  # Este data source proporciona:
  # - account_id: ID único de la cuenta AWS
  # - user_arn: ARN del usuario IAM autenticado
  # - arn: ARN general de la cuenta
}

################################################################################
# SECCIÓN 1: ALMACENAMIENTO (S3)
# Crea y configura el bucket S3 que almacenará los archivos del sitio
################################################################################

# Crear el bucket S3
# Este bucket almacenará todos los archivos de la galería de arte
resource "aws_s3_bucket" "sitio" {
  bucket = "poc-galeria-arte"  # Nombre único del bucket (debe ser único en TODO AWS)
  
  tags = {
    Name        = "POC Galeria Bucket"
    Description = "Bucket privado para almacenar archivos de la galería"
    Purpose     = "Almacenamiento principal del sitio"
  }
}

# Bloquear acceso público al bucket
# Por seguridad, bloqueamos TODOS los accesos públicos
# Solo CloudFront (a través de OAC) podrá acceder
resource "aws_s3_bucket_public_access_block" "sitio" {
  bucket = aws_s3_bucket.sitio.id
  
  # Bloquear ACLs públicas (no permitir permisos públicos vía ACL)
  block_public_acls = true
  
  # Bloquear políticas de bucket públicas (no permitir permisos públicos vía política)
  block_public_policy = true
  
  # Ignorar ACLs públicas existentes
  ignore_public_acls = true
  
  # Restringir acceso a buckets públicos
  restrict_public_buckets = true
}

# Política del bucket S3
# Define quién puede acceder al bucket y qué puede hacer
# Solo CloudFront (via OAC) tiene permiso de lectura
resource "aws_s3_bucket_policy" "sitio" {
  bucket = aws_s3_bucket.sitio.id
  
  # La política está en formato JSON codificada
  policy = jsonencode({
    Version = "2012-10-17"  # Versión estándar de AWS IAM
    Statement = [{
      # Tipo de acción: Permitir
      Effect = "Allow"
      
      # Quién: Solo el servicio CloudFront
      Principal = {
        Service = "cloudfront.amazonaws.com"
      }
      
      # Qué: Obtener/descargar objetos
      Action = "s3:GetObject"
      
      # Dónde: Todos los archivos del bucket (/*  = todos)
      Resource = "${aws_s3_bucket.sitio.arn}/*"
      
      # Condición de seguridad: Solo desde esta distribución CloudFront específica
      Condition = {
        StringEquals = {
          "AWS:SourceArn" = "arn:aws:cloudfront::${data.aws_caller_identity.current.account_id}:distribution/${aws_cloudfront_distribution.sitio.id}"
        }
      }
    }]
  })
}

# Subir archivos al bucket
# Este recurso copia todos los archivos de la carpeta local "public" al bucket S3
resource "aws_s3_object" "archivos" {
  # for_each = Iterar sobre cada archivo encontrado
  # fileset = Buscar archivos en la carpeta
  # "**/*" = Patrón que busca TODOS los archivos recursivamente
  for_each = fileset("${path.module}/public", "**/*")
  
  # Bucket destino donde se subirán los archivos
  bucket = aws_s3_bucket.sitio.id
  
  # Ruta del archivo en el bucket (mantiene estructura de carpetas)
  key = each.value
  
  # Ruta del archivo en la computadora local
  source = "${path.module}/public/${each.value}"
  
  # ETag: Hash del archivo para detectar cambios
  # Si el archivo cambia localmente, Terraform lo detecta y lo sube de nuevo
  etag = filemd5("${path.module}/public/${each.value}")
  
  # Tipo de contenido (MIME type) basado en la extensión del archivo
  # Esto le dice al navegador qué tipo de archivo es (HTML, CSS, imagen, etc.)
  content_type = lookup(
    {
      html = "text/html"              # Archivos HTML
      css  = "text/css"               # Hojas de estilos
      js   = "application/javascript" # Archivos JavaScript
      png  = "image/png"              # Imágenes PNG
      jpg  = "image/jpeg"             # Imágenes JPEG
      jpeg = "image/jpeg"             # Imágenes JPEG (alternativa)
      svg  = "image/svg+xml"          # Gráficos vectoriales
    },
    element(split(".", each.value), length(split(".", each.value)) - 1),  # Extrae la extensión
    "binary/octet-stream"  # Tipo por defecto para archivos desconocidos
  )
}

################################################################################
# SECCIÓN 2: CONTROL DE ACCESO (OAC - Origin Access Control)
# Configura cómo CloudFront accede de forma segura al bucket S3
################################################################################

# Crear OAC (Origin Access Control)
# OAC es el mecanismo moderno de seguridad que reemplaza OAI
# Permite que CloudFront acceda al bucket de forma segura sin hacer el bucket público
resource "aws_cloudfront_origin_access_control" "s3_oac" {
  name = "poc-galeria-oac"  # Nombre descriptivo
  
  description = "OAC para POC Galeria - Controla acceso de CloudFront a S3"
  
  # Tipo de origen: S3 (podría ser HTTP, etc.)
  origin_access_control_origin_type = "s3"
  
  # Siempre firmar: CloudFront siempre firma las solicitudes al bucket
  signing_behavior = "always"
  
  # Protocolo de firma: Signature Version 4 (más seguro)
  signing_protocol = "sigv4"
}

################################################################################
# SECCIÓN 3: DISTRIBUCIÓN DE CONTENIDO (CloudFront CDN)
# Configura CDN global para servir el sitio desde servidores cerca del usuario
################################################################################

# Crear distribución CloudFront
# CDN que cachea y distribuye tu sitio globalmente
resource "aws_cloudfront_distribution" "sitio" {
  # Configuración del origen (de dónde obtiene los archivos)
  origin {
    # Dominio del bucket S3 en la región específica
    domain_name = aws_s3_bucket.sitio.bucket_regional_domain_name
    
    # Identificador único del origen (se usa internamente)
    origin_id = "S3Origin"
    
    # Asociar el OAC para acceso seguro
    origin_access_control_id = aws_cloudfront_origin_access_control.s3_oac.id
   
  }

  # Descripción de la distribución (visible en AWS Console)
    comment = "POC Galeria de Arte - Distribución CDN para servir sitio estático desde S3"
  

  # Activar la distribución
  enabled = true
  
  # Archivo por defecto cuando accedes a la raíz (/)
  # Si alguien va a https://tudominio.com, sirve index.html
  default_root_object = "index.html"

  # Comportamiento por defecto para todas las solicitudes
  default_cache_behavior {
    # Métodos HTTP permitidos
    # GET: obtener archivos
    # HEAD: obtener metadata del archivo
    allowed_methods = ["GET", "HEAD"]
    
    # Métodos que se cachean (guardan en caché)
    cached_methods = ["GET", "HEAD"]
    
    # Cuál origen usar (debe coincidir con el origin_id)
    target_origin_id = "S3Origin"

    # Valores reenviados a S3
    forwarded_values {
      # No enviar query strings al origen
      # Ejemplo: ?id=123 no se envía a S3
      query_string = false

      # No enviar cookies
      cookies {
        forward = "none"
      }
    }

    # Política de protocolo de visualización
    # redirect-to-https = Si alguien accede por HTTP, redirige a HTTPS
    viewer_protocol_policy = "redirect-to-https"
    
    # TTL (Time To Live) - Cuánto tiempo cachear en el navegador
    min_ttl     = 0        # Mínimo: sin caché
    default_ttl = 3600     # Por defecto: 1 hora
    max_ttl     = 86400    # Máximo: 1 día
  }

  # Restricciones geográficas
  # Aquí puedes bloquear acceso desde ciertos países
  restrictions {
    geo_restriction {
      restriction_type = "none"  # Permitir desde cualquier país
      # Si usaras "whitelist", solo esos países podrían acceder
      # Si usaras "blacklist", esos países estarían bloqueados
    }
  }


  # ============================================================================
  # MANEJO DE ERRORES HTTP
  # ============================================================================
  # Personalizar páginas de error para códigos HTTP específicos
  
  # Error 404 (No encontrado)
  # Cuando el usuario solicita un archivo que no existe
  custom_error_response {
    error_code            = 404
    response_code         = 404
    response_page_path    = "/404.html"  # Debe existir en el bucket S3
    error_caching_min_ttl = 300          # Cachear el error por 5 minutos
  }
  
  # Error 403 (Acceso denegado)
  # Cuando CloudFront no tiene permisos para acceder al archivo
  custom_error_response {
    error_code            = 403
    response_code         = 403
    response_page_path    = "/403.html"  # Debe existir en el bucket S3
    error_caching_min_ttl = 300          # Cachear el error por 5 minutos
  }
  
  # Error 500 (Error interno del servidor)
  # Cuando S3 devuelve un error del servidor
  custom_error_response {
    error_code            = 500
    response_code         = 500
    response_page_path    = "/500.html"  # Debe existir en el bucket S3
    error_caching_min_ttl = 60           # Cachear el error por 1 minuto
  }
  
  # Error 503 (Servicio no disponible)
  # Cuando S3 está temporalmente no disponible
  custom_error_response {
    error_code            = 503
    response_code         = 503
    response_page_path    = "/503.html"  # Debe existir en el bucket S3
    error_caching_min_ttl = 60           # Cachear el error por 1 minuto
  }


  # Certificado SSL/TLS
  # cloudfront_default_certificate = Usar el certificado gratuito de CloudFront
  # Otros tipos: acm_certificate_arn (para certificados propios)
  viewer_certificate {
    cloudfront_default_certificate = true
  }

  # Etiquetas para organización
  tags = {
    Name        = "POC Galeria CloudFront"
    Description = "Distribución CDN para POC Galeria de Arte"
    Project     = "Galeria"
    Environment = "POC"
  }

 
}

################################################################################
# SECCIÓN 4: OUTPUTS (Salidas)
# Mostrar información útil después de crear los recursos
################################################################################

# URL de CloudFront para acceder al sitio
output "cloudfront_domain" {
  description = "Dominio de CloudFront para acceder al sitio"
  value       = aws_cloudfront_distribution.sitio.domain_name
  # Ejemplo: d111111abcdef8.cloudfront.net
}

# ID de la distribución CloudFront
output "cloudfront_distribution_id" {
  description = "ID de la distribución CloudFront"
  value       = aws_cloudfront_distribution.sitio.id
}

# ARN del bucket S3
output "s3_bucket_arn" {
  description = "ARN del bucket S3"
  value       = aws_s3_bucket.sitio.arn
}

# Nombre del bucket S3
output "s3_bucket_name" {
  description = "Nombre del bucket S3"
  value       = aws_s3_bucket.sitio.id
}