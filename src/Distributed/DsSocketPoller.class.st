"
I make the virtual machine look at its sockets while the image computes.

	poller := DsSocketPoller new.
	poller start.
	poller stop

The virtual machine looks for what the network brought only when the image gives up the processor, which Pharo does once no process has anything to do. A worker in the middle of a long task would never see that the task was cancelled or that its pool is gone, and an image that computes would not see the answers of its workers. I give up the processor for no time at all, two hundred times a second.
"
Class {
	#name : 'DsSocketPoller',
	#superclass : 'Object',
	#instVars : [
		'process'
	],
	#category : 'Distributed-Network',
	#package : 'Distributed',
	#tag : 'Network'
}

{ #category : 'accessing' }
DsSocketPoller >> milliseconds [
	"Between two looks."

	^ 5
]

{ #category : 'private' }
DsSocketPoller >> poll [

	| delay |
	delay := Delay forMilliseconds: self milliseconds.
	[
		delay wait.
		ProcessorScheduler relinquishProcessorForMicroseconds: 0 ] repeat
]

{ #category : 'operations' }
DsSocketPoller >> start [

	self stop.
	process := [ self poll ] forkAt: Processor lowIOPriority named: 'Socket poller'
]

{ #category : 'operations' }
DsSocketPoller >> stop [

	process ifNil: [ ^ self ].
	process terminate.
	process := nil
]
