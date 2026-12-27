"
I say that a connection cannot be encrypted, or that what came through it was changed on its way. My text says which. The connection is of no use any more, so who handles ConnectionClosed handles me too.

	[ connection nextFrame ] on: DsTlsFailure do: [ :error | error messageText ]
"
Class {
	#name : 'DsTlsFailure',
	#superclass : 'ConnectionClosed',
	#category : 'Distributed-Errors',
	#package : 'Distributed',
	#tag : 'Errors'
}

{ #category : 'signaling' }
DsTlsFailure >> signalAgain [
	"An exception is signalled once, and each process that uses the connection has to hear of me."

	^ self class signal: messageText
]
