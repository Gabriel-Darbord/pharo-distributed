"
I listen on a port and hand over each connection whose other side has proved that it knows the secret. I refuse the others before anything they sent is read as an object, and keep the reason.

	listener := DsListener
		address: #[ 127 0 0 1 ]
		port: 0
		secret: DsHandshake newSecret
		do: [ :connection :role :name | connection send: #beat id: 1 ].
	listener port.
	listener refusals.
	listener stop

Port 0 asks the system for a free one. An error in the block ends that connection only.
"
Class {
	#name : 'DsListener',
	#superclass : 'Object',
	#instVars : [
		'socket',
		'handshake',
		'action',
		'process',
		'refusals'
	],
	#category : 'Distributed-Network',
	#package : 'Distributed',
	#tag : 'Network'
}

{ #category : 'instance creation' }
DsListener class >> address: aByteArray port: anInteger handshake: aHandshake do: aBlock [

	^ self new
		  setHandshake: aHandshake action: aBlock;
		  listenOn: aByteArray port: anInteger;
		  yourself
]

{ #category : 'instance creation' }
DsListener class >> address: aByteArray port: anInteger secret: aSecret do: aBlock [
	"Nothing is encrypted: for this machine only."

	^ self
		  address: aByteArray
		  port: anInteger
		  handshake: (DsHandshake secret: aSecret)
		  do: aBlock
]

{ #category : 'private' }
DsListener >> acceptAll [

	[ socket isValid ] whileTrue: [
			| accepted |
			accepted := socket waitForAcceptFor: 10 ifClosed: [ nil ] ifTimedOut: [ nil ].
			accepted ifNotNil: [ [ self welcome: accepted ] forkAt: Processor userInterruptPriority named: 'Handshake of a pool' ] ]
]

{ #category : 'private' }
DsListener >> addressOf: aSocket [

	^ [ NetNameResolver stringFromAddress: aSocket remoteAddress ]
		  on: Error
		  do: [ :error | 'an address that is not known any more' ]
]

{ #category : 'operations' }
DsListener >> listenOn: aByteArray port: anInteger [

	socket := Socket newTCP.
	(DsSystem current isFree: anInteger on: aByteArray) ifFalse: [ self refusePort: anInteger because: 'another program has it' ].
	[
		socket
			setOption: 'SO_REUSEADDR' value: 1;
			listenOn: anInteger backlogSize: 64 interface: aByteArray ]
		on: SocketError
		do: [ :error | self refusePort: anInteger because: error description ].
	socket isValid & socket localPort isZero not ifFalse: [ self refusePort: anInteger because: 'the system refused it' ].
	process := [ self acceptAll ] forkAt: Processor userInterruptPriority named: 'Listener of a pool'
]

{ #category : 'accessing' }
DsListener >> port [

	^ socket localPort
]

{ #category : 'accessing' }
DsListener >> refusals [
	"The text of each refusal, the last ones only."

	^ refusals copy
]

{ #category : 'private' }
DsListener >> refuse: anAddress because: anError [

	refusals size > 100 ifTrue: [ refusals removeFirst ].
	refusals add: (String streamContents: [ :stream |
				 stream
					 print: DateAndTime now;
					 space;
					 nextPutAll: anAddress;
					 nextPutAll: ': ';
					 nextPutAll: anError messageText asString ])
]

{ #category : 'private' }
DsListener >> refusePort: anInteger because: aReason [

	socket closeAndDestroy.
	DsError signal: ('Cannot listen on port {1}: {2}' format: {
				 anInteger.
				 aReason })
]

{ #category : 'initialization' }
DsListener >> setHandshake: aHandshake action: aBlock [

	handshake := aHandshake.
	action := aBlock.
	refusals := OrderedCollection new
]

{ #category : 'operations' }
DsListener >> stop [

	process ifNotNil: [ process terminate ].
	socket closeAndDestroy: 0
]

{ #category : 'private' }
DsListener >> welcome: aSocket [

	| connection address |
	address := self addressOf: aSocket.
	[
		| roleAndName |
		connection := DsConnection on: aSocket.
		roleAndName := handshake admit: connection.
		action value: connection value: roleAndName key value: roleAndName value ]
		on: Error
		do: [ :error |
				self refuse: address because: error.
				aSocket closeAndDestroy: 0 ]
]
