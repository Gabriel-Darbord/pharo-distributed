"
I am what this library asks of the OpenSSL of pharo-http2 as a whole: its version, and errors that say what they mean here.

	DsOpenSSL version. ""'3' or '1.1'""

H2OpenSSLLibrary finds the files, and H2LibSSL and H2LibCrypto call them. The functions that pharo-http2 does not need are extensions of these two in this package.
"
Class {
	#name : 'DsOpenSSL',
	#superclass : 'Object',
	#category : 'Distributed-Encryption',
	#package : 'Distributed',
	#tag : 'Encryption'
}

{ #category : 'operations' }
DsOpenSSL class >> forgetSession [
	"A process of the image that was saved may have held the lock."

	H2OpenSSLLibrary initialize
]

{ #category : 'accessing' }
DsOpenSSL class >> version [
	"Answer the first version of which both libraries are there."

	^ [ H2OpenSSLLibrary version ]
		  on: H2TLSError
		  do: [ :error |
				  DsTlsFailure signal:
					  ('Connections between machines are encrypted, and no OpenSSL was found for that. {1}. {2}. A pool that is told to listen unprotected does without'
						   format: {
								   error messageText.
								   DsSystem current openSSLAdvice }) ]
]
