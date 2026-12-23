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

	super cancel.
	process terminate
]

{ #category : 'initialization' }
DsBackground >> start: aBlock priority: anInteger [

	process := [
		           [ self end: #read with: aBlock value ]
			           on: Error
			           do: [ :error | self fail: error freeze ] ] newProcess.
	process
		name: 'Distributed: in the background';
		priority: anInteger;
		resume
]
