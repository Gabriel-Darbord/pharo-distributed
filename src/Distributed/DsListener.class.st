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
DsListener class >> address: aByteArray port: anInteger secret: aSecret do: aBlock [

	^ self new
		  setHandshake: (DsHandshake secret: aSecret) action: aBlock;
		  listenOn: aByteArray port: anInteger;
		  yourself
]

{ #category : 'private' }
DsListener >> acceptAll [

	[ socket isValid ] whileTrue: [
			| accepted |
			accepted := socket waitForAcceptFor: 10 ifClosed: [ nil ] ifTimedOut: [ nil ].
			accepted ifNotNil: [ [ self welcome: accepted ] forkAt: Processor userInterruptPriority named: 'Handshake of a pool' ] ]
]

{ #category : 'operations' }
DsListener >> listenOn: aByteArray port: anInteger [

	socket := Socket newTCP.
	socket
		setOption: 'SO_REUSEADDR' value: 1;
		listenOn: anInteger backlogSize: 64 interface: aByteArray.
	socket isValid & socket localPort isZero not ifFalse: [
			socket closeAndDestroy.
			DsError signal: ('Cannot listen on port {1}' format: { anInteger }) ].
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
DsListener >> refuse: aSocket because: anError [

	| address |
	address := [ NetNameResolver stringFromAddress: aSocket remoteAddress ]
		           on: Error
		           do: [ :error | 'an address that is not known any more' ].
	refusals size > 100 ifTrue: [ refusals removeFirst ].
	refusals add: (String streamContents: [ :stream |
				 stream
					 print: DateAndTime now;
					 space;
					 nextPutAll: address;
					 nextPutAll: ': ';
					 nextPutAll: anError messageText asString ])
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

	| connection |
	[
		| roleAndName |
		connection := DsConnection on: aSocket.
		roleAndName := handshake admit: connection.
		action value: connection value: roleAndName key value: roleAndName value ]
		on: Error
		do: [ :error |
				self refuse: aSocket because: error.
				aSocket closeAndDestroy: 0 ]
]
