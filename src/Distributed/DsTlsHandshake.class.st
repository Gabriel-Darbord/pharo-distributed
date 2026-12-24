"
I open a connection between two machines: I encrypt it with TLS first, and what my superclass exchanges then goes through that.

	""The side that listens""
	(DsTlsHandshake secret: 'a long shared secret') admit: connection.
	""The side that connects""
	(DsTlsHandshake secret: 'a long shared secret') join: connection as: 'task' name: 'worker 1'

The certificates of TLS already prove that both sides have the secret (see DsTlsContext). The exchange that follows gives the role and the name of who connects, and refuses another version of the protocol.
"
Class {
	#name : 'DsTlsHandshake',
	#superclass : 'DsHandshake',
	#instVars : [
		'context'
	],
	#category : 'Distributed-Encryption',
	#package : 'Distributed',
	#tag : 'Encryption'
}

{ #category : 'private' }
DsTlsHandshake >> prepare: aConnection listens: aBoolean [

	aConnection encryptWith: context listens: aBoolean
]

{ #category : 'private' }
DsTlsHandshake >> refuseAfter: aConnectionClosed [
	"TLS often knows why."

	(aConnectionClosed isKindOf: DsTlsFailure) ifTrue: [ DsRefused signal: aConnectionClosed messageText ].
	super refuseAfter: aConnectionClosed
]

{ #category : 'initialization' }
DsTlsHandshake >> setSecret: aByteArray [

	super setSecret: aByteArray.
	context := DsTlsContext secret: aByteArray
]
