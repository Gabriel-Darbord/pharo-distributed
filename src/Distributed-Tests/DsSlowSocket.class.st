"
I stand for a socket whose other side reads slowly: I take ten bytes each time that a test allows it. What I took can be read from me.

	socket := DsSlowSocket new.
	connection := DsConnection new
		              setInput: socket output: socket;
		              yourself.
	[ connection send: #result id: 1 bytes: (ByteArray new: 100) ] fork.
	socket take: 3.
	""""a part of the message is there""""
	socket takeAll
"
Class {
	#name : 'DsSlowSocket',
	#superclass : 'Object',
	#instVars : [
		'data',
		'position',
		'permits',
		'isClosed'
	],
	#category : 'Distributed-Tests-Processes',
	#package : 'Distributed-Tests',
	#tag : 'Processes'
}

{ #category : 'closing' }
DsSlowSocket >> closeAndDestroy: seconds [

	isClosed := true.
	self takeAll
]

{ #category : 'initialization' }
DsSlowSocket >> initialize [

	super initialize.
	data := OrderedCollection new.
	position := 0.
	permits := Semaphore new.
	isClosed := false
]

{ #category : 'testing' }
DsSlowSocket >> isConnected [

	^ true
]

{ #category : 'testing' }
DsSlowSocket >> isValid [

	^ true
]

{ #category : 'accessing' }
DsSlowSocket >> receiveDataInto: aByteArray startingAt: start [
	"Wait for data, and answer how many bytes there were. 0 means that nothing more comes."

	| count |
	[ isClosed or: [ data size > position ] ] whileFalse: [ 1 milliSecond wait ].
	count := aByteArray size - start + 1 min: data size - position.
	0 to: count - 1 do: [ :offset | aByteArray at: start + offset put: (data at: position + offset + 1) ].
	position := position + count.
	^ count
]

{ #category : 'accessing' }
DsSlowSocket >> sendSomeData: aByteArray startIndex: start count: count for: seconds [

	| size |
	permits wait.
	size := count min: 10.
	data addAll: (aByteArray copyFrom: start to: start + size - 1).
	^ size
]

{ #category : 'accessing' }
DsSlowSocket >> take: count [
	"Let the other side send that many times ten bytes."

	count timesRepeat: [ permits signal ]
]

{ #category : 'accessing' }
DsSlowSocket >> takeAll [
	"Let it send without waiting from now on."

	self take: 1000
]

{ #category : 'accessing' }
DsSlowSocket >> waitForDataFor: seconds [

	data size > position ifFalse: [ ConnectionTimedOut signal: 'No data' ]
]
