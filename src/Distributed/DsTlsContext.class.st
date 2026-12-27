"
I am what all the encrypted connections with one secret share: a key and a certificate made from the secret, and the settings of TLS.

	context := DsTlsContext secret: 'a long shared secret' asByteArray.
	session := context newSessionThatListens: false

Who has the secret makes the same key and, byte for byte, the same certificate, because nothing in it depends on the machine or the time. Both sides of a connection show this certificate, and each accepts that one only. To show it, one must have the key, and TLS checks that. So each side knows that the other one has the secret, and the user has no file to make, to copy or to renew.

The key comes from the secret through scrypt, which takes some hundredths of a second and much memory. It makes trying many secrets slow, but a secret that a person invented can still be found: DsHandshake class>>newSecret answers one that cannot.

I allow TLS 1.3 only, with one cipher, and no resumed sessions. `docs/design.md` says why, and which other ways were refused.
"
Class {
	#name : 'DsTlsContext',
	#superclass : 'Object',
	#instVars : [
		'handle'
	],
	#category : 'Distributed-Encryption',
	#package : 'Distributed',
	#tag : 'Encryption'
}

{ #category : 'instance creation' }
DsTlsContext class >> secret: aByteArray [

	^ self new
		  setSecret: aByteArray;
		  yourself
]

{ #category : 'accessing' }
DsTlsContext >> address [

	^ handle address
]

{ #category : 'accessing' }
DsTlsContext >> cipher [
	"The only one that I allow."

	^ 'TLS_AES_256_GCM_SHA384'
]

{ #category : 'private' }
DsTlsContext >> crypto [

	^ DsLibCrypto uniqueInstance
]

{ #category : 'private' }
DsTlsContext >> demandCertificate [
	"Of the side that connects too: without the second flag, it could show none."

	| verifyPeer failWithoutCertificate |
	verifyPeer := 1.
	failWithoutCertificate := 2.
	self ssl setVerifyMode: verifyPeer + failWithoutCertificate context: self address
]

{ #category : 'private' }
DsTlsContext >> identifyWith: seed [
	"Show the certificate, and accept no other one."

	| key certificate |
	key := self crypto newKeyFrom: seed.
	certificate := self crypto newCertificate.
	^ [
		  self demandCertificate.
		  (self write: certificate for: key) and: [
				  (self ssl useCertificate: certificate context: self address) = 1 and: [
						  (self ssl useKey: key context: self address) = 1 and: [
							  (self crypto trust: certificate in: (self ssl certificateStoreOf: self address)) = 1 ] ] ] ] ensure: [
			  self crypto
				  freeCertificate: certificate;
				  freeKey: key ]
]

{ #category : 'accessing' }
DsTlsContext >> lowestProtocol [
	"TLS 1.3."

	^ 16r0304
]

{ #category : 'operations' }
DsTlsContext >> newSessionThatListens: aBoolean [

	^ DsTlsSession context: self listens: aBoolean
]

{ #category : 'private' }
DsTlsContext >> openWith: secret [
	"Answer what is wrong, or nil."

	| seed |
	self crypto clearErrors.
	seed := ByteArray new: 32.
	(self stretch: secret into: seed) ifFalse: [ ^ self reason ].
	handle := DsOpenSSLHandle
		          on: self ssl newContext
		          library: self ssl
		          selector: #freeContext:
		          owner: self.
	^ (self restrict and: [ self identifyWith: seed ]) ifFalse: [ self reason ]
]

{ #category : 'private' }
DsTlsContext >> reason [

	^ (self crypto textOfError: self crypto nextError) ifNil: [ 'it does not say why' ]
]

{ #category : 'private' }
DsTlsContext >> restrict [
	"Answer whether OpenSSL took each setting. A session is never resumed: the certificates are looked at each time."

	| setLowestProtocol setSessionCache noCache |
	setLowestProtocol := 123.
	setSessionCache := 44.
	noCache := 0.
	self ssl controlContext: self address command: setSessionCache number: noCache.
	^ (self ssl controlContext: self address command: setLowestProtocol number: self lowestProtocol) = 1 and: [
		  (self ssl setCiphers: self cipher context: self address) = 1 and: [ (self ssl setTicketCount: 0 context: self address) = 1 ] ]
]

{ #category : 'initialization' }
DsTlsContext >> setSecret: aByteArray [

	| problem |
	DsOpenSSL version. "signals when there is none"
	problem := DsOpenSSL critical: [ self openWith: aByteArray ].
	problem ifNotNil: [ DsTlsFailure signal: 'OpenSSL cannot be used to encrypt connections: ' , problem ]
]

{ #category : 'private' }
DsTlsContext >> ssl [

	^ DsLibSSL uniqueInstance
]

{ #category : 'private' }
DsTlsContext >> stretch: secret into: seed [
	"These numbers are those of the paper of scrypt for a user who waits, doubled: 32 MB. Another number makes another key, so that old and new versions of me refuse each other."

	| salt |
	salt := 'pharo-distributed, key 1' asByteArray.
	^ (self crypto
		   stretch: secret
		   size: secret size
		   salt: salt
		   size: salt size
		   cost: 1 << 15
		   blockSize: 8
		   parallel: 1
		   memory: 64 * 1024 * 1024
		   into: seed
		   size: seed size) = 1
]

{ #category : 'private' }
DsTlsContext >> write: certificate for: key [
	"Every byte must be the same on each machine: no random number, and no time of today. It never expires, which is what the last second of 9999 means (RFC 5280): the secret is what one changes. Answer whether it worked."

	| name version3 |
	version3 := 2.
	name := self crypto subjectOf: certificate.
	^ {
		  (self crypto setVersion: version3 certificate: certificate).
		  (self crypto setNumber: (self crypto serialNumberOf: certificate) to: 1).
		  (self crypto setTime: (self crypto beginOf: certificate) to: '20000101000000Z').
		  (self crypto setTime: (self crypto endOf: certificate) to: '99991231235959Z').
		  (self crypto addCommonName: 'pharo-distributed' to: name).
		  (self crypto setIssuer: name certificate: certificate).
		  (self crypto setKey: key certificate: certificate).
		  (self crypto sign: certificate with: key) } allSatisfy: [ :each | each > 0 ]
]
