;; Media Asset Management Platform
;; Smart contract for digital storage, metadata management, version control, and distribution coordination

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-status (err u104))

;; Data Variables
(define-data-var next-asset-id uint u1)
(define-data-var next-collection-id uint u1)
(define-data-var next-version-id uint u1)
(define-data-var next-distribution-id uint u1)

;; Data Maps
(define-map media-assets
  { asset-id: uint }
  {
    asset-name: (string-ascii 100),
    asset-type: (string-ascii 30),
    file-hash: (string-ascii 64),
    file-size: uint,
    owner: principal,
    created-date: uint,
    current-version: uint,
    access-level: (string-ascii 20),
    collection-id: uint
  }
)

(define-map asset-collections
  { collection-id: uint }
  {
    collection-name: (string-ascii 100),
    collection-description: (string-ascii 500),
    owner: principal,
    created-date: uint,
    total-assets: uint,
    public-access: bool
  }
)

(define-map asset-metadata
  { asset-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    tags: (string-ascii 200),
    resolution: (string-ascii 20),
    duration: uint,
    format: (string-ascii 20),
    creator: (string-ascii 100),
    license-type: (string-ascii 50)
  }
)

(define-map asset-versions
  { version-id: uint }
  {
    asset-id: uint,
    version-number: uint,
    file-hash: (string-ascii 64),
    changes-description: (string-ascii 300),
    created-by: principal,
    created-date: uint,
    file-size: uint
  }
)

(define-map distribution-channels
  { distribution-id: uint }
  {
    asset-id: uint,
    channel-name: (string-ascii 100),
    distribution-url: (string-ascii 200),
    distributed-by: principal,
    distribution-date: uint,
    access-count: uint,
    status: (string-ascii 20)
  }
)

(define-map access-permissions
  { asset-id: uint, user-principal: principal }
  {
    permission-level: (string-ascii 20),
    granted-by: principal,
    granted-date: uint,
    expires-at: uint,
    can-edit: bool,
    can-distribute: bool
  }
)

;; Public Functions

;; Create a new asset collection
(define-public (create-collection (collection-name (string-ascii 100)) (collection-description (string-ascii 500)) (public-access bool))
  (let ((collection-id (var-get next-collection-id)))
    (map-set asset-collections
      { collection-id: collection-id }
      {
        collection-name: collection-name,
        collection-description: collection-description,
        owner: tx-sender,
        created-date: stacks-block-height,
        total-assets: u0,
        public-access: public-access
      }
    )
    (var-set next-collection-id (+ collection-id u1))
    (ok collection-id)
  )
)

;; Upload a new media asset
(define-public (upload-asset (asset-name (string-ascii 100)) (asset-type (string-ascii 30)) (file-hash (string-ascii 64)) (file-size uint) (access-level (string-ascii 20)) (collection-id uint))
  (let (
    (asset-id (var-get next-asset-id))
    (collection-data (unwrap! (map-get? asset-collections { collection-id: collection-id }) err-not-found))
  )
    (asserts! (or (is-eq tx-sender (get owner collection-data)) (get public-access collection-data)) err-unauthorized)
    (map-set media-assets
      { asset-id: asset-id }
      {
        asset-name: asset-name,
        asset-type: asset-type,
        file-hash: file-hash,
        file-size: file-size,
        owner: tx-sender,
        created-date: stacks-block-height,
        current-version: u1,
        access-level: access-level,
        collection-id: collection-id
      }
    )
    ;; Update collection asset count
    (map-set asset-collections
      { collection-id: collection-id }
      (merge collection-data { total-assets: (+ (get total-assets collection-data) u1) })
    )
    (var-set next-asset-id (+ asset-id u1))
    (ok asset-id)
  )
)

;; Add metadata to an asset
(define-public (add-metadata (asset-id uint) (title (string-ascii 100)) (description (string-ascii 500)) (tags (string-ascii 200)) (resolution (string-ascii 20)) (duration uint) (format (string-ascii 20)) (creator (string-ascii 100)) (license-type (string-ascii 50)))
  (let (
    (asset-data (unwrap! (map-get? media-assets { asset-id: asset-id }) err-not-found))
  )
    (asserts! (is-eq tx-sender (get owner asset-data)) err-unauthorized)
    (map-set asset-metadata
      { asset-id: asset-id }
      {
        title: title,
        description: description,
        tags: tags,
        resolution: resolution,
        duration: duration,
        format: format,
        creator: creator,
        license-type: license-type
      }
    )
    (ok true)
  )
)

;; Create a new version of an asset
(define-public (create-version (asset-id uint) (file-hash (string-ascii 64)) (changes-description (string-ascii 300)) (file-size uint))
  (let (
    (version-id (var-get next-version-id))
    (asset-data (unwrap! (map-get? media-assets { asset-id: asset-id }) err-not-found))
    (new-version-number (+ (get current-version asset-data) u1))
  )
    (asserts! (is-eq tx-sender (get owner asset-data)) err-unauthorized)
    (map-set asset-versions
      { version-id: version-id }
      {
        asset-id: asset-id,
        version-number: new-version-number,
        file-hash: file-hash,
        changes-description: changes-description,
        created-by: tx-sender,
        created-date: stacks-block-height,
        file-size: file-size
      }
    )
    ;; Update asset current version
    (map-set media-assets
      { asset-id: asset-id }
      (merge asset-data {
        current-version: new-version-number,
        file-hash: file-hash,
        file-size: file-size
      })
    )
    (var-set next-version-id (+ version-id u1))
    (ok version-id)
  )
)

;; Grant access permissions to a user
(define-public (grant-access (asset-id uint) (user-principal principal) (permission-level (string-ascii 20)) (expires-at uint) (can-edit bool) (can-distribute bool))
  (let (
    (asset-data (unwrap! (map-get? media-assets { asset-id: asset-id }) err-not-found))
  )
    (asserts! (is-eq tx-sender (get owner asset-data)) err-unauthorized)
    (map-set access-permissions
      { asset-id: asset-id, user-principal: user-principal }
      {
        permission-level: permission-level,
        granted-by: tx-sender,
        granted-date: stacks-block-height,
        expires-at: expires-at,
        can-edit: can-edit,
        can-distribute: can-distribute
      }
    )
    (ok true)
  )
)

;; Create distribution channel
(define-public (create-distribution (asset-id uint) (channel-name (string-ascii 100)) (distribution-url (string-ascii 200)))
  (let (
    (distribution-id (var-get next-distribution-id))
    (asset-data (unwrap! (map-get? media-assets { asset-id: asset-id }) err-not-found))
  )
    (asserts! (or (is-eq tx-sender (get owner asset-data)) (has-distribute-permission asset-id tx-sender)) err-unauthorized)
    (map-set distribution-channels
      { distribution-id: distribution-id }
      {
        asset-id: asset-id,
        channel-name: channel-name,
        distribution-url: distribution-url,
        distributed-by: tx-sender,
        distribution-date: stacks-block-height,
        access-count: u0,
        status: "active"
      }
    )
    (var-set next-distribution-id (+ distribution-id u1))
    (ok distribution-id)
  )
)

;; Update distribution access count
(define-public (track-access (distribution-id uint))
  (let (
    (distribution-data (unwrap! (map-get? distribution-channels { distribution-id: distribution-id }) err-not-found))
  )
    (map-set distribution-channels
      { distribution-id: distribution-id }
      (merge distribution-data { access-count: (+ (get access-count distribution-data) u1) })
    )
    (ok true)
  )
)

;; Update asset access level
(define-public (update-access-level (asset-id uint) (new-access-level (string-ascii 20)))
  (let (
    (asset-data (unwrap! (map-get? media-assets { asset-id: asset-id }) err-not-found))
  )
    (asserts! (is-eq tx-sender (get owner asset-data)) err-unauthorized)
    (map-set media-assets
      { asset-id: asset-id }
      (merge asset-data { access-level: new-access-level })
    )
    (ok true)
  )
)

;; Transfer asset ownership
(define-public (transfer-ownership (asset-id uint) (new-owner principal))
  (let (
    (asset-data (unwrap! (map-get? media-assets { asset-id: asset-id }) err-not-found))
  )
    (asserts! (is-eq tx-sender (get owner asset-data)) err-unauthorized)
    (map-set media-assets
      { asset-id: asset-id }
      (merge asset-data { owner: new-owner })
    )
    (ok true)
  )
)

;; Helper function to check distribute permission
(define-private (has-distribute-permission (asset-id uint) (user principal))
  (match (map-get? access-permissions { asset-id: asset-id, user-principal: user })
    permission-data (and (get can-distribute permission-data) (> (get expires-at permission-data) stacks-block-height))
    false
  )
)

;; Read-only Functions

;; Get asset information
(define-read-only (get-asset (asset-id uint))
  (map-get? media-assets { asset-id: asset-id })
)

;; Get collection information
(define-read-only (get-collection (collection-id uint))
  (map-get? asset-collections { collection-id: collection-id })
)

;; Get asset metadata
(define-read-only (get-metadata (asset-id uint))
  (map-get? asset-metadata { asset-id: asset-id })
)

;; Get asset version
(define-read-only (get-version (version-id uint))
  (map-get? asset-versions { version-id: version-id })
)

;; Get distribution channel
(define-read-only (get-distribution (distribution-id uint))
  (map-get? distribution-channels { distribution-id: distribution-id })
)

;; Get access permissions
(define-read-only (get-permissions (asset-id uint) (user-principal principal))
  (map-get? access-permissions { asset-id: asset-id, user-principal: user-principal })
)

;; Get next asset ID
(define-read-only (get-next-asset-id)
  (var-get next-asset-id)
)

;; Get next collection ID
(define-read-only (get-next-collection-id)
  (var-get next-collection-id)
)

;; Get next version ID
(define-read-only (get-next-version-id)
  (var-get next-version-id)
)

;; Get next distribution ID
(define-read-only (get-next-distribution-id)
  (var-get next-distribution-id)
)


;; title: asset-platform
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

