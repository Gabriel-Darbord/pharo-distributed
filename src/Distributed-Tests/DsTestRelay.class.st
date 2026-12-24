"
I stand between two sides of a connection, as somebody on the network can. I pass on the records of TLS, keep a copy of all of them, and can change what goes through me.

	relay := DsTestRelay to: aPort.
	relay onNextDataDo: [ :record | { record. record } ]. ""sends it twice""
	relay port.
	relay seen. ""the bytes of both directions""
	relay stop
"
Class {
	#name : 'DsTestRelay',
	#superclass : 'Object',
	#instVars : [
		'listening',
		'sockets',
		'target',
		'seen',
		'action'
	],
	#category : 'Distributed-Tests-Network',
	#package : 'Distributed-Tests',
	#tag : 'Network'
}

{ #category : 'instance creation' }
DsTestRelay class >> to: aPort [

	^ self new
		  listenFor: aPort;
		  yourself
]

{ #category : 'private' }
DsTestRelay >> acceptAll [

	[ listening isValid ] whileTrue: [
		(listening waitForAcceptFor: 1 ifClosed: [ nil ] ifTimedOut: [ nil ]) ifNotNil: [ :accepted | self connect: accepted ] ]
]

{ #category : 'private' }
DsTestRelay >> connect: aSocket [

	| other |
	other := Socket newTCP.
	other connectTo: #[ 127 0 0 1 ] port: target waitForConnectionFor: 5.
	sockets
		add: aSocket;
		add: other.
	[ self passFrom: aSocket to: other ] forkAt: Processor userInterruptPriority named: 'Relay of a test'.
	[ self passFrom: other to: aSocket ] forkAt: Processor userInterruptPriority named: 'Relay of a test'
]

{ #category : 'initialization' }
DsTestRelay >> initialize [

	super initialize.
	sockets := OrderedCollection new.
	seen := WriteStream on: (ByteArray new: 1000).
	action := [ :record | { record } ]
]

{ #category : 'operations' }
DsTestRelay >> listenFor: aPort [

	target := aPort.
	listening := sockets add: Socket newTCP.
	listening listenOn: 0 backlogSize: 4 interface: #[ 127 0 0 1 ].
	[ self acceptAll ] forkAt: Processor userInterruptPriority named: 'Relay of a test'
]

{ #category : 'private' }
DsTestRelay >> next: size from: aSocket [

	| result received |
	result := ByteArray new: size.
	received := 0.
	[ received < size ] whileTrue: [
			| some |
			some := aSocket receiveDataInto: result startingAt: received + 1.
			some = 0 ifTrue: [ ConnectionClosed signal ].
			received := received + some ].
	^ result
]

{ #category : 'operations' }
DsTestRelay >> onNextDataDo: aBlock [
	"The block gets the next record from now on that is large, and answers the records to send in its place."

	action := [ :record |
		          record size > 1000
			          ifTrue: [
					          action := [ :other | { other } ].
					          aBlock value: record ]
			          ifFalse: [ { record } ] ]
]

{ #category : 'private' }
DsTestRelay >> pass: record to: aSocket [

	seen nextPutAll: record.
	(action value: record) do: [ :each | aSocket sendData: each ]
]

{ #category : 'private' }
DsTestRelay >> passFrom: aSocket to: anotherSocket [
	"Until one of the two closes."

	[ [ self pass: (self recordFrom: aSocket) to: anotherSocket ] repeat ]
		on: Error
		do: [ :error |
				aSocket closeAndDestroy: 0.
				anotherSocket closeAndDestroy: 0 ]
]

{ #category : 'accessing' }
DsTestRelay >> port [

	^ listening localPort
]

{ #category : 'private' }
DsTestRelay >> recordFrom: aSocket [
	"Five bytes, of which the last two are the size of what follows."

	| header |
	header := self next: 5 from: aSocket.
	^ header , (self next: (header at: 4) * 256 + (header at: 5) from: aSocket)
]

{ #category : 'accessing' }
DsTestRelay >> seen [

	^ seen contents
]

{ #category : 'operations' }
DsTestRelay >> stop [

	sockets do: [ :each | each closeAndDestroy: 0 ]
]
