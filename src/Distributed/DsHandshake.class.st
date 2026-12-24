"
I make the two sides of a new connection prove to each other that they know the same secret, before either of them reads an object from the other. The secret itself never leaves.

	""The side that listens""
	(DsHandshake secret: 'a long shared secret') admit: connection.
	""The side that connects""
	(DsHandshake secret: 'a long shared secret') join: connection as: 'task' name: 'worker 1'

1. The side that listens sends 32 random bytes.
2. The side that connects answers with 32 random bytes of its own, its role, its name, and the HMAC-SHA256 of all that with the secret as its key.
3. The side that listens checks it, and sends the HMAC of the same data under another label.
4. The side that connects checks that.

Until then a frame has at most #largestFrame bytes, and the whole exchange at most #timeLimit seconds. I signal DsRefused when a check fails, and close the connection.

I prove who is there when the connection opens. I do not encrypt what goes through it afterwards, and do not sign it: this is for two processes of one machine. My subclass DsTlsHandshake does both, for two machines.
"
Class {
	#name : 'DsHandshake',
	#superclass : 'Object',
	#instVars : [
		'secret'
	],
	#category : 'Distributed-Network',
	#package : 'Distributed',
	#tag : 'Network'
}

{ #category : 'accessing' }
DsHandshake class >> newSecret [
	"Answer a random secret as text, to give to the workers of other machines."

	^ (self randomBytes: 32) hex
]

{ #category : 'accessing' }
DsHandshake class >> randomBytes: count [

	^ '/dev/urandom' asFileReference binaryReadStreamDo: [ :stream | stream next: count ]
]

{ #category : 'instance creation' }
DsHandshake class >> secret: aStringOrByteArray [
	"A short secret can be found by trying: who sees one handshake can try without end, and asks nobody."

	| bytes |
	bytes := aStringOrByteArray isString
		         ifTrue: [ aStringOrByteArray utf8Encoded ]
		         ifFalse: [ aStringOrByteArray ].
	bytes size < 16 ifTrue: [ DsError signal: 'The secret must have at least 16 bytes. DsHandshake newSecret answers one' ].
	^ self new
		  setSecret: bytes;
		  yourself
]

{ #category : 'instance creation' }
DsHandshake class >> secret: aStringOrByteArray encrypts: aBoolean [
	"Answer a handshake that encrypts the connection first, or one that does not."

	^ (aBoolean
		   ifTrue: [ DsTlsHandshake ]
		   ifFalse: [ self ]) secret: aStringOrByteArray
]

{ #category : 'handshake' }
DsHandshake >> admit: aConnection [
	"The side that listens. Answer the role -> the name of who is there."

	^ self
		  on: aConnection
		  do: [
				  | nonce answer proof data |
				  self prepare: aConnection listens: true.
				  nonce := self class randomBytes: 32.
				  aConnection send: #challenge id: self version bytes: nonce.
				  answer := self next: #answer from: aConnection.
				  answer size > 65 ifFalse: [ self refuse: 'did not answer the challenge' ].
				  proof := answer first: 32.
				  data := nonce , (answer allButFirst: 32).
				  (self is: proof equalTo: (self proofOf: data as: 'join')) ifFalse: [ self refuse: 'does not know the secret' ].
				  aConnection send: #proof id: self version bytes: (self proofOf: data as: 'admit').
				  self roleAndNameFrom: (answer allButFirst: 64) ]
]

{ #category : 'private' }
DsHandshake >> is: aByteArray equalTo: anotherByteArray [
	"Look at every byte, so that the time taken says nothing about how many were right."

	| difference |
	aByteArray size = anotherByteArray size ifFalse: [ ^ false ].
	difference := 0.
	aByteArray with: anotherByteArray do: [ :one :other | difference := difference bitOr: (one bitXor: other) ].
	^ difference = 0
]

{ #category : 'handshake' }
DsHandshake >> join: aConnection as: aRole name: aName [
	"The side that connects."

	self
		on: aConnection
		do: [
				| nonce data |
				self prepare: aConnection listens: false.
				nonce := self next: #challenge from: aConnection.
				data := (self class randomBytes: 32) , (aRole , ' ' , aName) utf8Encoded.
				aConnection send: #answer id: self version bytes: (self proofOf: nonce , data as: 'join') , data.
				(self is: (self next: #proof from: aConnection) equalTo: (self proofOf: nonce , data as: 'admit')) ifFalse: [
					self refuse: 'does not know the secret' ] ]
]

{ #category : 'accessing' }
DsHandshake >> largestFrame [

	^ 1024
]

{ #category : 'private' }
DsHandshake >> next: aKind from: aConnection [

	| frame |
	frame := aConnection nextFrameUpTo: self largestFrame.
	(frame kind = aKind and: [ frame id = self version ]) ifFalse: [ self refuse: 'speaks another protocol' ].
	^ frame bytes
]

{ #category : 'private' }
DsHandshake >> on: aConnection do: aBlock [

	| isDone |
	isDone := false.
	aConnection closeAfter: self timeLimit unless: [ isDone ].
	^ [
		  | result |
		  result := [ aBlock value ]
			            on: ConnectionClosed
			            do: [ :error | self refuseAfter: error ].
		  isDone := true.
		  result ] ensure: [ isDone ifFalse: [ aConnection close ] ]
]

{ #category : 'private' }
DsHandshake >> prepare: aConnection listens: aBoolean [
	"The connection stays as it is."

	
]

{ #category : 'private' }
DsHandshake >> proofOf: aByteArray as: aLabel [

	^ (HMAC on: SHA256)
		  key: secret;
		  digestMessage: aLabel asByteArray , aByteArray
]

{ #category : 'private' }
DsHandshake >> refuse: aReason [

	DsRefused signal: 'The other side ' , aReason
]

{ #category : 'private' }
DsHandshake >> refuseAfter: aConnectionClosed [

	self refuse:
		'closed the connection before both sides had proved that they know the secret. This also happens when only one of them encrypts'
]

{ #category : 'private' }
DsHandshake >> roleAndNameFrom: aByteArray [

	| text |
	text := aByteArray utf8Decoded.
	^ (text copyUpTo: Character space) -> (text copyAfter: Character space)
]

{ #category : 'initialization' }
DsHandshake >> setSecret: aByteArray [

	secret := aByteArray
]

{ #category : 'accessing' }
DsHandshake >> timeLimit [
	"In seconds."

	^ 10
]

{ #category : 'accessing' }
DsHandshake >> version [
	"Two sides of different versions refuse each other."

	^ 2
]
