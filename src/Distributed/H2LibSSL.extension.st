Extension { #name : 'H2LibSSL' }

{ #category : '*Distributed' }
H2LibSSL >> cipherOf: ssl [

	^ self nameOfCipher: (self currentCipherOf: ssl)
]

{ #category : '*Distributed' }
H2LibSSL >> currentCipherOf: ssl [

	^ self ffiCall: #( void * SSL_get_current_cipher #( void * ssl ) )
]

{ #category : '*Distributed' }
H2LibSSL >> methodOfBothSides [

	^ self ffiCall: #( void * TLS_method #( ) )
]

{ #category : '*Distributed' }
H2LibSSL >> nameOfCipher: cipher [

	^ self ffiCall: #( String SSL_CIPHER_get_name #( void * cipher ) )
]

{ #category : '*Distributed' }
H2LibSSL >> renewKeyOf: ssl [
	"The 0 asks the other side for nothing in return."

	^ self ffiCall: #( int SSL_key_update #( void * ssl , int 0 ) )
]

{ #category : '*Distributed' }
H2LibSSL >> setCiphers: aString context: context [
	"Those of TLS 1.3."

	^ self ffiCall: #( int SSL_CTX_set_ciphersuites #( void * context , String aString ) )
]
