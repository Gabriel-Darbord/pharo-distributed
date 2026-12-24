"
I am the processes that work for one pool on this machine, known by the directory of the pool.

	group := DsSystem current groupOf: aDirectory.
	group open.
	DsProcess startImage: anImageFile memory: 536870912 arguments: #( ) log: aLogFile group: group

When the image of the pool has died, its workers find it out by themselves, and the one that gets true from #endOthers removes the directory. On Unix each may do so at the same time: a file that somebody has open can be deleted. So there I do nothing.
"
Class {
	#name : 'DsProcessGroup',
	#superclass : 'Object',
	#instVars : [
		'directory'
	],
	#category : 'Distributed-System',
	#package : 'Distributed',
	#tag : 'System'
}

{ #category : 'instance creation' }
DsProcessGroup class >> directory: aFileReference [

	^ self new
		  setDirectory: aFileReference;
		  yourself
]

{ #category : 'operations' }
DsProcessGroup >> close [
	"For the pool, when it needs me no more. The processes go on."

	
]

{ #category : 'operations' }
DsProcessGroup >> endAbandoned [
	"For another pool, which has found out that mine is dead: end what still runs."

	
]

{ #category : 'operations' }
DsProcessGroup >> endOthers [
	"For a process of mine that has found out that the pool is dead. Answer whether it is the one that cleans up."

	^ true
]

{ #category : 'operations' }
DsProcessGroup >> open [
	"For the pool, before it starts the first process."

	
]

{ #category : 'initialization' }
DsProcessGroup >> setDirectory: aFileReference [

	directory := aFileReference
]
