"
I am the value of a block that this image evaluates in a process of its own, to go on while the jobs of the block run.

	future := pool inBackground: [ (pool linesOf: 'words.txt') size ].
	future value

Who cancels me ends the process, and with it the job that the block waits for.
"
Class {
	#name : 'DsBackground',
	#superclass : 'DsFuture',
	#instVars : [
		'process'
	],
	#category : 'Distributed-Tasks',
	#package : 'Distributed',
	#tag : 'Tasks'
}

{ #category : 'operations' }
DsBackground >> cancel [

	DsUndisturbed value: [
			super cancel.
			process terminate ]
]

{ #category : 'private - ending' }
DsBackground >> endWithoutValue [

	self isDone ifTrue: [ ^ self ].
	self fail: (DsCancelled new
			 messageText: 'The process of the block was ended before the block had a value';
			 yourself)
]

{ #category : 'initialization' }
DsBackground >> start: aBlock priority: anInteger [
	"The block may also end its process itself, or somebody else ends it. Nobody would wait for a value then."

	process := [
		           [
			           [ self end: #read with: aBlock value ]
				           on: Error
				           do: [ :error | self fail: error freeze ] ] ensure: [ self endWithoutValue ] ] newProcess.
	process
		name: 'Distributed: in the background';
		priority: anInteger;
		resume
]
